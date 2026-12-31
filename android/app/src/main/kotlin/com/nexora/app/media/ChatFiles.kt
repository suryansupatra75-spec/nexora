package com.nexora.app.media

import android.app.Activity
import android.content.ClipData
import android.content.Intent
import android.net.ConnectivityManager
import android.net.NetworkCapabilities
import android.net.Uri
import android.os.Build
import android.widget.Toast
import android.provider.OpenableColumns
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel
import java.io.ByteArrayOutputStream
import java.util.concurrent.Executors

// Only access the exact document explicitly selected by the user.
class ChatFiles(private val activity: Activity, messenger: BinaryMessenger) {
    private companion object {
        const val PICK_ONLINE = 6431
        const val SAVE = 6432
        const val PICK_NEARBY = 6433
    }

    private val channel = MethodChannel(messenger, "com.nexora.app/chat_files")
    private val io = Executors.newSingleThreadExecutor()
    private var pending: MethodChannel.Result? = null
    private var output: ByteArray? = null
    private val types = arrayOf("image/jpeg", "image/png", "image/webp", "application/pdf",
        "text/plain", "application/vnd.openxmlformats-officedocument.wordprocessingml.document")
    private val maxBytes = 5 * 1024 * 1024

    init {
        channel.setMethodCallHandler { call, reply ->
            if (call.method == "internetAvailable") {
                reply.success(internetAvailable())
                return@setMethodCallHandler
            }
            if (pending != null) {
                reply.error("busy", "File picker busy", null)
                return@setMethodCallHandler
            }
            val saving = call.method == "save"
            val nearby = call.method == "quickShare"
            if (!saving && !nearby && call.method != "pick") {
                reply.notImplemented()
                return@setMethodCallHandler
            }
            pending = reply
            try {
                val intent = if (saving) {
                    output = requireNotNull(call.argument<ByteArray>("bytes"))
                    require(output!!.size in 1..maxBytes)
                    Intent(Intent.ACTION_CREATE_DOCUMENT).apply {
                        type = types.first { it == call.argument<String>("mime") }
                        putExtra(Intent.EXTRA_TITLE, call.argument<String>("name"))
                    }
                } else {
                    Intent(Intent.ACTION_OPEN_DOCUMENT).apply {
                        type = "*/*"
                        if (nearby) {
                            putExtra(Intent.EXTRA_LOCAL_ONLY, true)
                        } else {
                            putExtra(Intent.EXTRA_MIME_TYPES, types)
                        }
                    }
                }
                intent.addCategory(Intent.CATEGORY_OPENABLE)
                val request = when {
                    saving -> SAVE
                    nearby -> PICK_NEARBY
                    else -> PICK_ONLINE
                }
                activity.startActivityForResult(intent, request)
            } catch (_: Exception) {
                finish(null, "Could not open the file picker")
            }
        }
    }

    // Read the default network at each tap. Wi-Fi alone can be a captive portal.
    @Suppress("DEPRECATION")
    private fun internetAvailable(): Boolean? {
        val manager = activity.getSystemService(android.content.Context.CONNECTIVITY_SERVICE)
            as? ConnectivityManager ?: return null
        return try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                val network = manager.activeNetwork ?: return false
                val caps = manager.getNetworkCapabilities(network) ?: return null
                caps.hasCapability(NetworkCapabilities.NET_CAPABILITY_INTERNET) &&
                    caps.hasCapability(NetworkCapabilities.NET_CAPABILITY_VALIDATED)
            } else {
                manager.activeNetworkInfo?.isConnected == true
            }
        } catch (_: SecurityException) {
            null // Let the user choose if Android cannot provide a reliable status.
        }
    }

    fun result(request: Int, status: Int, data: Intent?): Boolean {
        if (request != PICK_ONLINE && request != SAVE && request != PICK_NEARBY) return false
        val uri = data?.data
        if (status != Activity.RESULT_OK || uri == null || pending == null) {
            finish(null)
            return true
        }
        if (request == PICK_NEARBY) {
            shareNearby(uri)
            return true
        }
        val bytes = output
        io.execute {
            try {
                require(uri.scheme == "content")
                val resolver = activity.contentResolver
                val value: Any = if (request == SAVE) {
                    requireNotNull(resolver.openOutputStream(uri, "wt")).use { it.write(requireNotNull(bytes)) }
                    true
                } else {
                    val mime = requireNotNull(resolver.getType(uri))
                    require(mime in types)
                    val name = resolver.query(uri, arrayOf(OpenableColumns.DISPLAY_NAME), null, null, null)
                        ?.use { if (it.moveToFirst()) it.getString(0) else null } ?: "Document"
                    val buffer = ByteArray(16384)
                    val out = ByteArrayOutputStream()
                    requireNotNull(resolver.openInputStream(uri)).use { input ->
                        while (true) {
                            val read = input.read(buffer)
                            if (read < 0) break
                            require(out.size() + read <= maxBytes)
                            out.write(buffer, 0, read)
                        }
                    }
                    require(out.size() > 0)
                    mapOf("bytes" to out.toByteArray(), "mime" to mime, "name" to name)
                }
                activity.runOnUiThread { finish(value) }
            } catch (_: Exception) {
                activity.runOnUiThread { finish(null, "Choose a supported file up to 5 MB or check file access.") }
            }
        }
        return true
    }

    // Delegate the picker URI directly. No byte copy, upload or persistent grant.
    private fun shareNearby(uri: Uri) {
        io.execute {
            val mime = try {
                require(uri.scheme == "content")
                activity.contentResolver.getType(uri) ?: "application/octet-stream"
            } catch (_: Exception) {
                activity.runOnUiThread { finish(null, "Cannot read the selected file") }
                return@execute
            }
            activity.runOnUiThread {
                if (pending == null || activity.isFinishing || activity.isDestroyed) {
                    finish(null)
                    return@runOnUiThread
                }
                try {
                    val send = Intent(Intent.ACTION_SEND).apply {
                        type = mime
                        putExtra(Intent.EXTRA_STREAM, uri)
                        clipData = ClipData.newRawUri("Shared file", uri)
                        addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                    }
                    activity.startActivity(Intent.createChooser(send, "Choose Quick Share"))
                    Toast.makeText(activity, "Choose Quick Share, then verify the device", Toast.LENGTH_LONG).show()
                    // Android does not return a transfer receipt.
                    finish(null)
                } catch (_: Exception) {
                    finish(null, "Android sharing unavailable")
                }
            }
        }
    }

    private fun finish(value: Any?, error: String? = null) {
        val result = pending
        pending = null
        output = null
        if (error == null) result?.success(value) else result?.error("file", error, null)
    }

    fun dispose() {
        channel.setMethodCallHandler(null)
        finish(null)
        io.shutdownNow()
    }
}
