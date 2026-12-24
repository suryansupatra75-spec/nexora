package com.nexora.app.storage

import android.content.Context
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.File

/**
 * Zero-dependency app-private JSON store using Android `context.filesDir`.
 * Data stays strictly inside the app sandbox and persists across restarts.
 */
class LocalStoreBridge(
    private val context: Context,
    messenger: BinaryMessenger,
) : MethodChannel.MethodCallHandler {

    private val channel = MethodChannel(messenger, CHANNEL)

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
                try {
                    val file = File(context.filesDir, "$key.json")
                    result.success(if (file.exists()) file.readText() else null)
                } catch (e: Exception) {
                    result.error("READ_FAILED", e.message, null)
                }
            }
            "write" -> {
                val key = call.argument<String>("key")?.trim().orEmpty()
                val value = call.argument<String>("value")
                if (!KEY_REGEX.matches(key) || value == null) {
                    result.error("INVALID_ARGS", "Invalid key or value.", null)
                    return
                }
                try {
                    val file = File(context.filesDir, "$key.json")
                    file.writeText(value)
                    result.success(true)
                } catch (e: Exception) {
                    result.error("WRITE_FAILED", e.message, null)
                }
            }
            "delete" -> {
                val key = call.argument<String>("key")?.trim().orEmpty()
                if (!KEY_REGEX.matches(key)) {
                    result.error("INVALID_KEY", "Invalid storage key.", null)
                    return
                }
                try {
                    val file = File(context.filesDir, "$key.json")
                    if (file.exists()) file.delete()
                    result.success(true)
                } catch (e: Exception) {
                    result.error("DELETE_FAILED", e.message, null)
                }
            }
            else -> result.notImplemented()
        }
    }

    fun dispose() {
        channel.setMethodCallHandler(null)
    }

    companion object {
        const val CHANNEL = "com.nexora.app/storage"
        private val KEY_REGEX = Regex("^[a-z0-9_]{1,40}$")
    }
}
