package com.nexora.app.storage

import android.content.Context
import android.os.Handler
import android.os.Looper
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.util.concurrent.ExecutorService
import java.util.concurrent.Executors

/**
 * Zero-dependency app-private JSON store using Android `context.filesDir`.
 * Data stays strictly inside the app sandbox and persists across restarts.
 */
class LocalStoreBridge(
    private val context: Context,
    messenger: BinaryMessenger,
) : MethodChannel.MethodCallHandler {

    private val channel = MethodChannel(messenger, CHANNEL)
    private val executor: ExecutorService = Executors.newSingleThreadExecutor()
    private val mainHandler = Handler(Looper.getMainLooper())

    init {
        channel.setMethodCallHandler(this)
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "read" -> {
                val key = call.argument<String>("key")?.trim().orEmpty()
                if (!KEY_REGEX.matches(key)) {
                    result.error("INVALID_KEY", "Invalid storage key.", null)
                    return
                }
                executor.execute {
                    try {
                        val file = File(context.filesDir, "$key.json")
                        val content = if (file.exists()) file.readText() else null
                        mainHandler.post { result.success(content) }
                    } catch (e: Exception) {
                        mainHandler.post { result.error("READ_FAILED", e.message, null) }
                    }
                }
            }
            "write" -> {
                val key = call.argument<String>("key")?.trim().orEmpty()
                val value = call.argument<String>("value")
                if (!KEY_REGEX.matches(key) || value == null) {
                    result.error("INVALID_ARGS", "Invalid key or value.", null)
                    return
                }
                executor.execute {
                    try {
                        val target = File(context.filesDir, "$key.json")
                        val tmp = File(context.filesDir, "$key.json.tmp")
                        tmp.writeText(value)
                        if (!tmp.renameTo(target)) {
                            tmp.copyTo(target, overwrite = true)
                            tmp.delete()
                        }
                        mainHandler.post { result.success(true) }
                    } catch (e: Exception) {
                        mainHandler.post { result.error("WRITE_FAILED", e.message, null) }
                    }
                }
            }
            "delete" -> {
                val key = call.argument<String>("key")?.trim().orEmpty()
                if (!KEY_REGEX.matches(key)) {
                    result.error("INVALID_KEY", "Invalid storage key.", null)
                    return
                }
                executor.execute {
                    try {
                        val file = File(context.filesDir, "$key.json")
                        if (file.exists()) file.delete()
                        val tmp = File(context.filesDir, "$key.json.tmp")
                        if (tmp.exists()) tmp.delete()
                        mainHandler.post { result.success(true) }
                    } catch (e: Exception) {
                        mainHandler.post { result.error("DELETE_FAILED", e.message, null) }
                    }
                }
            }
            else -> result.notImplemented()
        }
    }

    fun dispose() {
        channel.setMethodCallHandler(null)
        executor.shutdown()
    }

    companion object {
        const val CHANNEL = "com.nexora.app/storage"
        private val KEY_REGEX = Regex("^[a-z0-9_]{1,40}$")
    }
}
