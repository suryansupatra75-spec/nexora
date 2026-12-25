package com.nexora.app.media

import android.app.Activity
import android.content.ActivityNotFoundException
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Handler
import android.os.Looper
import android.provider.OpenableColumns
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.io.FileOutputStream
import java.io.IOException
import java.util.Locale
import java.util.UUID
import java.util.concurrent.Executors

/**
 * Zero-dependency native Android photo gallery picker using
 * `Intent.ACTION_OPEN_DOCUMENT` (works on Android 7-15 without broad
 * `READ_MEDIA_IMAGES` storage permissions).
 *
 * Selected images are validated (JPG/PNG/WebP MIME/extension + magic bytes,
 * max 8 MB) and copied into app-private `context.filesDir/media/<uuid>.<ext>`
 * so they persist across app restarts and work offline without URLs.
 */
class MediaPickerBridge(
    private val activity: Activity,
    messenger: BinaryMessenger,
) : MethodChannel.MethodCallHandler {

    private val appContext: Context = activity.applicationContext
    private val channel = MethodChannel(messenger, CHANNEL)
    private val mainHandler = Handler(Looper.getMainLooper())
    private val executor = Executors.newSingleThreadExecutor()

    private var pendingResult: MethodChannel.Result? = null
    private var pendingAllowMultiple: Boolean = false
    private var pendingMaxCount: Int = MAX_MULTIPLE_IMAGES

    @Volatile
    private var isDisposed: Boolean = false

    init {
        channel.setMethodCallHandler(this)
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "pickImage" -> launchPicker(
                allowMultiple = false,
                maxCount = 1,
                result = result,
            )
            "pickMultipleImages" -> {
                val requested = (call.argument<Any>("maxCount") as? Number)?.toInt()
                    ?: MAX_MULTIPLE_IMAGES
                val clamped = requested.coerceIn(1, MAX_MULTIPLE_IMAGES)
                launchPicker(
                    allowMultiple = true,
                    maxCount = clamped,
                    result = result,
                )
            }
            "deleteMedia" -> handleDeleteMedia(call, result)
            "clearAllMedia" -> handleClearAllMedia(result)
            else -> result.notImplemented()
        }
    }

    fun onActivityResult(
        requestCode: Int,
        resultCode: Int,
        data: Intent?,
    ): Boolean {
        if (requestCode != REQUEST_PICK_IMAGE &&
            requestCode != REQUEST_PICK_MULTIPLE_IMAGES
        ) {
            return false
        }

        val callback = pendingResult ?: return true
        val allowMultiple = pendingAllowMultiple
        val maxCount = pendingMaxCount
        pendingResult = null
        pendingAllowMultiple = false
        pendingMaxCount = MAX_MULTIPLE_IMAGES

        if (resultCode != Activity.RESULT_OK || data == null) {
            callback.success(if (allowMultiple) emptyList<String>() else null)
            return true
        }

        val uris = extractUris(data, allowMultiple, maxCount)
        if (uris.isEmpty()) {
            callback.success(if (allowMultiple) emptyList<String>() else null)
            return true
        }

        executor.execute {
            if (isDisposed) return@execute
            if (allowMultiple) {
                handleMultipleSelection(uris, callback)
            } else {
                handleSingleSelection(uris.first(), callback)
            }
        }
        return true
    }

    fun dispose() {
        isDisposed = true
        channel.setMethodCallHandler(null)
        pendingResult = null
        pendingAllowMultiple = false
        pendingMaxCount = MAX_MULTIPLE_IMAGES
        executor.shutdownNow()
    }

    private fun launchPicker(
        allowMultiple: Boolean,
        maxCount: Int,
        result: MethodChannel.Result,
    ) {
        cancelPendingRequest()

        val intent = Intent(Intent.ACTION_OPEN_DOCUMENT).apply {
            addCategory(Intent.CATEGORY_OPENABLE)
            type = "image/*"
            putExtra(Intent.EXTRA_MIME_TYPES, SUPPORTED_MIME_TYPES)
            if (allowMultiple) {
                putExtra(Intent.EXTRA_ALLOW_MULTIPLE, true)
            }
        }

        val requestCode = if (allowMultiple) {
            REQUEST_PICK_MULTIPLE_IMAGES
        } else {
            REQUEST_PICK_IMAGE
        }

        pendingResult = result
        pendingAllowMultiple = allowMultiple
        pendingMaxCount = maxCount

        try {
            activity.startActivityForResult(intent, requestCode)
        } catch (e: ActivityNotFoundException) {
            clearPendingRequest()
            result.error(
                "PICKER_UNAVAILABLE",
                "No document picker is available on this device.",
                null,
            )
        } catch (e: Exception) {
            clearPendingRequest()
            result.error(
                "PICKER_FAILED",
                e.message ?: "Could not open the photo picker.",
                null,
            )
        }
    }

    private fun cancelPendingRequest() {
        val previous = pendingResult ?: return
        val wasMultiple = pendingAllowMultiple
        clearPendingRequest()
        previous.success(if (wasMultiple) emptyList<String>() else null)
    }

    private fun clearPendingRequest() {
        pendingResult = null
        pendingAllowMultiple = false
        pendingMaxCount = MAX_MULTIPLE_IMAGES
    }

    private fun extractUris(
        data: Intent,
        allowMultiple: Boolean,
        maxCount: Int,
    ): List<Uri> {
        val uris = ArrayList<Uri>()
        val clipData = data.clipData
        if (clipData != null) {
            for (i in 0 until clipData.itemCount) {
                val uri = clipData.getItemAt(i)?.uri
                if (uri != null) {
                    uris.add(uri)
                }
            }
        } else {
            data.data?.let { uris.add(it) }
        }
        val limit = if (allowMultiple) maxCount else 1
        return uris.distinct().take(limit)
    }

    private fun handleSingleSelection(
        uri: Uri,
        callback: MethodChannel.Result,
    ) {
        try {
            val savedPath = copyUriToPrivateMedia(uri)
            postToMain { callback.success(savedPath) }
        } catch (e: MediaValidationException) {
            postToMain { callback.error(e.code, e.message, null) }
        } catch (e: SecurityException) {
            postToMain {
                callback.error(
                    "PERMISSION_DENIED",
                    e.message ?: "Permission denied reading selected image.",
                    null,
                )
            }
        } catch (e: Exception) {
            postToMain {
                callback.error(
                    "COPY_FAILED",
                    e.message ?: "Failed to import selected image.",
                    null,
                )
            }
        }
    }

    private fun handleMultipleSelection(
        uris: List<Uri>,
        callback: MethodChannel.Result,
    ) {
        val savedPaths = ArrayList<String>(uris.size)
        var firstError: MediaValidationException? = null

        for (uri in uris) {
            if (isDisposed) return
            try {
                savedPaths.add(copyUriToPrivateMedia(uri))
            } catch (e: MediaValidationException) {
                if (firstError == null) firstError = e
            } catch (e: SecurityException) {
                if (firstError == null) {
                    firstError = MediaValidationException(
                        "PERMISSION_DENIED",
                        e.message ?: "Permission denied reading selected image.",
                    )
                }
            } catch (e: Exception) {
                if (firstError == null) {
                    firstError = MediaValidationException(
                        "COPY_FAILED",
                        e.message ?: "Failed to import selected image.",
                    )
                }
            }
        }

        val capturedError = firstError
        if (savedPaths.isEmpty() && capturedError != null) {
            postToMain {
                callback.error(capturedError.code, capturedError.message, null)
            }
        } else {
            postToMain { callback.success(savedPaths) }
        }
    }

    private fun copyUriToPrivateMedia(uri: Uri): String {
        val resolver = appContext.contentResolver
        val meta = queryDocumentMeta(uri)

        if (meta.sizeBytes != null && meta.sizeBytes > MAX_FILE_BYTES) {
            throw MediaValidationException(
                "FILE_TOO_LARGE",
                "Image must be 8 MB or smaller.",
            )
        }

        val declaredExt = resolveDeclaredExtension(
            mimeType = resolver.getType(uri),
            displayName = meta.displayName,
            uri = uri,
        )
        if (declaredExt == null) {
            throw MediaValidationException(
                "UNSUPPORTED_FORMAT",
                "Only JPG, PNG, and WebP images are supported.",
            )
        }

        val mediaDir = File(appContext.filesDir, MEDIA_DIR_NAME)
        if (!mediaDir.exists() && !mediaDir.mkdirs()) {
            throw MediaValidationException(
                "WRITE_FAILED",
                "Could not prepare media storage directory.",
            )
        }

        val tempFile = File(mediaDir, ".tmp-${UUID.randomUUID()}")
        val header = ByteArray(HEADER_BYTES)
        var headerLen = 0
        var totalBytes = 0L

        try {
            val input = resolver.openInputStream(uri)
                ?: throw MediaValidationException(
                    "READ_FAILED",
                    "Could not open selected image.",
                )

            input.use { stream ->
                FileOutputStream(tempFile).use { output ->
                    val buffer = ByteArray(COPY_BUFFER_BYTES)
                    while (true) {
                        if (isDisposed) {
                            throw MediaValidationException(
                                "CANCELLED",
                                "Media import was cancelled.",
                            )
                        }
                        val read = stream.read(buffer)
                        if (read == -1) break
                        if (headerLen < HEADER_BYTES) {
                            val toCopy = minOf(read, HEADER_BYTES - headerLen)
                            System.arraycopy(buffer, 0, header, headerLen, toCopy)
                            headerLen += toCopy
                        }
                        totalBytes += read
                        if (totalBytes > MAX_FILE_BYTES) {
                            throw MediaValidationException(
                                "FILE_TOO_LARGE",
                                "Image must be 8 MB or smaller.",
                            )
                        }
                        output.write(buffer, 0, read)
                    }
                    output.flush()
                }
            }

            if (totalBytes <= 0L) {
                throw MediaValidationException(
                    "READ_FAILED",
                    "Selected image is empty.",
                )
            }

            val verifiedExt = detectImageExtension(header, headerLen)
                ?: throw MediaValidationException(
                    "UNSUPPORTED_FORMAT",
                    "Only JPG, PNG, and WebP images are supported.",
                )

            val destFile = File(mediaDir, "${UUID.randomUUID()}.$verifiedExt")
            if (!tempFile.renameTo(destFile)) {
                throw MediaValidationException(
                    "WRITE_FAILED",
                    "Could not save selected image.",
                )
            }
            return destFile.canonicalPath
        } catch (e: IOException) {
            tempFile.delete()
            throw MediaValidationException(
                "COPY_FAILED",
                e.message ?: "Failed to copy selected image.",
            )
        } catch (e: Exception) {
            tempFile.delete()
            throw e
        }
    }

    private fun handleDeleteMedia(call: MethodCall, result: MethodChannel.Result) {
        val rawPath = call.argument<String>("path")?.trim().orEmpty()
        if (rawPath.isEmpty() || rawPath.indexOf('\u0000') >= 0) {
            result.error("INVALID_PATH", "A valid media file path is required.", null)
            return
        }

        try {
            val mediaDir = File(appContext.filesDir, MEDIA_DIR_NAME).canonicalFile
            val target = File(rawPath).canonicalFile
            val mediaPrefix = mediaDir.path + File.separator

            if (!target.path.startsWith(mediaPrefix) || target.isDirectory) {
                result.error(
                    "INVALID_PATH",
                    "Only app-private media files may be deleted.",
                    null,
                )
                return
            }

            if (!target.exists()) {
                result.success(false)
                return
            }
            result.success(target.delete())
        } catch (e: Exception) {
            result.error(
                "DELETE_FAILED",
                e.message ?: "Could not delete media file.",
                null,
            )
        }
    }

    private fun handleClearAllMedia(result: MethodChannel.Result) {
        executor.execute {
            try {
                val mediaDir = File(appContext.filesDir, MEDIA_DIR_NAME)
                if (mediaDir.exists() && mediaDir.isDirectory) {
                    val canonicalDir = mediaDir.canonicalFile
                    val prefix = canonicalDir.path + File.separator
                    canonicalDir.listFiles()?.forEach { entry ->
                        try {
                            val canonicalEntry = entry.canonicalFile
                            if (canonicalEntry.path.startsWith(prefix) &&
                                canonicalEntry.isFile
                            ) {
                                canonicalEntry.delete()
                            }
                        } catch (_: Exception) {
                            // Best-effort cleanup; continue with remaining files.
                        }
                    }
                }
            } catch (_: Exception) {
                // Ensure account deletion cleanup still completes cleanly.
            }
            postToMain { result.success(true) }
        }
    }

    private fun resolveDeclaredExtension(
        mimeType: String?,
        displayName: String?,
        uri: Uri,
    ): String? {
        val normalizedMime = mimeType?.trim()?.lowercase(Locale.US).orEmpty()
        if (normalizedMime.isNotEmpty() &&
            normalizedMime != "application/octet-stream"
        ) {
            return ALLOWED_MIME_EXTENSIONS[normalizedMime]
        }

        val nameExt = extractExtension(displayName)
        if (nameExt != null && ALLOWED_EXTENSIONS.contains(nameExt)) {
            return nameExt
        }

        val segmentExt = extractExtension(uri.lastPathSegment)
        if (segmentExt != null && ALLOWED_EXTENSIONS.contains(segmentExt)) {
            return segmentExt
        }
        return null
    }

    private fun extractExtension(name: String?): String? {
        if (name.isNullOrBlank()) return null
        val dotIndex = name.lastIndexOf('.')
        if (dotIndex < 0 || dotIndex >= name.length - 1) return null
        val raw = name.substring(dotIndex + 1).trim().lowercase(Locale.US)
        return if (raw == "jpeg") "jpg" else raw
    }

    private fun detectImageExtension(header: ByteArray, length: Int): String? {
        if (length >= 3 &&
            header[0] == 0xFF.toByte() &&
            header[1] == 0xD8.toByte() &&
            header[2] == 0xFF.toByte()
        ) {
            return "jpg"
        }

        if (length >= 8 &&
            header[0] == 0x89.toByte() &&
            header[1] == 0x50.toByte() &&
            header[2] == 0x4E.toByte() &&
            header[3] == 0x47.toByte() &&
            header[4] == 0x0D.toByte() &&
            header[5] == 0x0A.toByte() &&
            header[6] == 0x1A.toByte() &&
            header[7] == 0x0A.toByte()
        ) {
            return "png"
        }

        if (length >= 12 &&
            header[0] == 'R'.code.toByte() &&
            header[1] == 'I'.code.toByte() &&
            header[2] == 'F'.code.toByte() &&
            header[3] == 'F'.code.toByte() &&
            header[8] == 'W'.code.toByte() &&
            header[9] == 'E'.code.toByte() &&
            header[10] == 'B'.code.toByte() &&
            header[11] == 'P'.code.toByte()
        ) {
            return "webp"
        }

        return null
    }

    private fun queryDocumentMeta(uri: Uri): DocumentMeta {
        var displayName: String? = null
        var sizeBytes: Long? = null
        val projection = arrayOf(
            OpenableColumns.DISPLAY_NAME,
            OpenableColumns.SIZE,
        )
        try {
            appContext.contentResolver
                .query(uri, projection, null, null, null)
                ?.use { cursor ->
                    if (cursor.moveToFirst()) {
                        val nameIndex = cursor.getColumnIndex(
                            OpenableColumns.DISPLAY_NAME,
                        )
                        if (nameIndex >= 0 && !cursor.isNull(nameIndex)) {
                            displayName = cursor.getString(nameIndex)
                        }
                        val sizeIndex = cursor.getColumnIndex(
                            OpenableColumns.SIZE,
                        )
                        if (sizeIndex >= 0 && !cursor.isNull(sizeIndex)) {
                            val value = cursor.getLong(sizeIndex)
                            if (value >= 0L) {
                                sizeBytes = value
                            }
                        }
                    }
                }
        } catch (_: Exception) {
            // Validation still proceeds via MIME, URI segment, size cap, and magic bytes.
        }
        return DocumentMeta(displayName = displayName, sizeBytes = sizeBytes)
    }

    private fun postToMain(block: () -> Unit) {
        mainHandler.post {
            if (!isDisposed) {
                block()
            }
        }
    }

    private data class DocumentMeta(
        val displayName: String?,
        val sizeBytes: Long?,
    )

    private class MediaValidationException(
        val code: String,
        override val message: String,
    ) : RuntimeException(message)

    companion object {
        const val CHANNEL = "com.nexora.app/media"
        const val REQUEST_PICK_IMAGE = 4301
        const val REQUEST_PICK_MULTIPLE_IMAGES = 4302
        const val MEDIA_DIR_NAME = "media"
        const val MAX_FILE_BYTES = 8L * 1024L * 1024L
        const val MAX_MULTIPLE_IMAGES = 6
        private const val COPY_BUFFER_BYTES = 16 * 1024
        private const val HEADER_BYTES = 12

        private val SUPPORTED_MIME_TYPES = arrayOf(
            "image/jpeg",
            "image/png",
            "image/webp",
        )

        private val ALLOWED_MIME_EXTENSIONS = mapOf(
            "image/jpeg" to "jpg",
            "image/jpg" to "jpg",
            "image/pjpeg" to "jpg",
            "image/png" to "png",
            "image/webp" to "webp",
        )

        private val ALLOWED_EXTENSIONS = setOf("jpg", "png", "webp")
    }
}
