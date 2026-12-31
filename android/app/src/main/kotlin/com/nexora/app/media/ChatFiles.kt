package com.nexora.app.media

import android.app.Activity
import android.content.Intent
import android.provider.OpenableColumns
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel
import java.io.ByteArrayOutputStream
import java.util.concurrent.Executors

// Only access the exact document explicitly selected by the user.
class ChatFiles(private val activity: Activity, messenger: BinaryMessenger) {
    private val channel = MethodChannel(messenger, "com.nexora.app/chat_files")
    private val io = Executors.newSingleThreadExecutor()
    private var pending: MethodChannel.Result? = null
    private var output: ByteArray? = null
    private val types = arrayOf("image/jpeg", "image/png", "image/webp", "application/pdf",
        "text/plain", "application/vnd.openxmlformats-officedocument.wordprocessingml.document")
    private val maxBytes = 5 * 1024 * 1024

    init {
        channel.setMethodCallHandler { call, reply ->
            if (pending != null) {
                reply.error("busy", "File picker busy", null)
                return@setMethodCallHandler
            }
            val saving = call.method == "save"
            if (!saving && call.method != "pick") {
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
                        putExtra(Intent.EXTRA_MIME_TYPES, types)
                    }
                }
                intent.addCategory(Intent.CATEGORY_OPENABLE)
                activity.startActivityForResult(intent, if (saving) 6432 else 6431)
            } catch (_: Exception) {
                finish(null, "Could not open the file picker")
            }
        }
    }

    fun result(request: Int, status: Int, data: Intent?): Boolean {
        if (request != 6431 && request != 6432) return false
        val uri = data?.data
        if (status != Activity.RESULT_OK || uri == null || pending == null) {
            finish(null)
            return true
        }
        val bytes = output
        io.execute {
            try {
                require(uri.scheme == "content")
                val resolver = activity.contentResolver
                val value: Any = if (request == 6432) {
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
