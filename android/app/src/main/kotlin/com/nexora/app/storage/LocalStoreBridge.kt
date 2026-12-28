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
import java.util.concurrent.RejectedExecutionException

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
    @Volatile
    private var isDisposed = false

    init {
        channel.setMethodCallHandler(this)
    }

    private fun runOnStore(block: () -> Unit) {
        if (isDisposed || executor.isShutdown) return
        try {
            executor.execute(block)
        } catch (_: RejectedExecutionException) {
            // Engine disposed concurrently; ignore safely.
        }
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        if (isDisposed) return
        when (call.method) {
            "read" -> {
                val key = call.argument<String>("key")?.trim().orEmpty()
                if (!KEY_REGEX.matches(key)) {
                    result.error("INVALID_KEY", "Invalid storage key.", null)
                    return
                }
                runOnStore {
                    try {
                        val file = File(context.filesDir, "$key.json")
                        val content = if (file.exists()) file.readText() else null
                        if (!isDisposed) {
                            mainHandler.post { if (!isDisposed) result.success(content) }
                        }
                    } catch (e: Exception) {
                        if (!isDisposed) {
                            mainHandler.post {
                                if (!isDisposed) result.error("READ_FAILED", e.message, null)
                            }
                        }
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
                runOnStore {
                    try {
                        val target = File(context.filesDir, "$key.json")
                        val tmp = File(context.filesDir, "$key.json.tmp")
                        tmp.writeText(value)
                        if (!tmp.renameTo(target)) {
                            tmp.copyTo(target, overwrite = true)
                            tmp.delete()
                        }
                        if (!isDisposed) {
                            mainHandler.post { if (!isDisposed) result.success(true) }
                        }
                    } catch (e: Exception) {
                        if (!isDisposed) {
                            mainHandler.post {
                                if (!isDisposed) result.error("WRITE_FAILED", e.message, null)
                            }
                        }
                    }
                }
            }
            "delete" -> {
                val key = call.argument<String>("key")?.trim().orEmpty()
                if (!KEY_REGEX.matches(key)) {
                    result.error("INVALID_KEY", "Invalid storage key.", null)
                    return
                }
                runOnStore {
                    try {
                        val file = File(context.filesDir, "$key.json")
                        if (file.exists()) file.delete()
                        val tmp = File(context.filesDir, "$key.json.tmp")
                        if (tmp.exists()) tmp.delete()
                        if (!isDisposed) {
                            mainHandler.post { if (!isDisposed) result.success(true) }
                        }
                    } catch (e: Exception) {
                        if (!isDisposed) {
                            mainHandler.post {
                                if (!isDisposed) result.error("DELETE_FAILED", e.message, null)
                            }
                        }
                    }
                }
            }
            else -> result.notImplemented()
        }
    }

    fun dispose() {
        isDisposed = true
        channel.setMethodCallHandler(null)
        executor.shutdown()
    }

    companion object {
        const val CHANNEL = "com.nexora.app/storage"
        private val KEY_REGEX = Regex("^[a-z0-9_]{1,40}$")
    }
}
