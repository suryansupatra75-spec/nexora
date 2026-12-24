package com.nexora.app.ble

import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

/**
 * Isolated native Android BLE boundary for NEXORA.
 *
 * Phase 1 provides a safe state-machine stub (discovery is ALWAYS OFF by default).
 * Phase 3 replaces the stub internals with BluetoothLeAdvertiser / BluetoothLeScanner,
 * runtime permission checks, and rotating ephemeral IDs without changing the Flutter UI.
 *
 * Privacy invariant: never broadcast or emit personal information (email, phone, name)
 * or claim exact meter distances over BLE.
 */
class BleBridge(messenger: BinaryMessenger) : MethodChannel.MethodCallHandler, EventChannel.StreamHandler {
    private val methodChannel = MethodChannel(messenger, METHOD_CHANNEL)
    private val eventChannel = EventChannel(messenger, EVENT_CHANNEL)
    private var eventSink: EventChannel.EventSink? = null

    // Always OFF by default per Rule 8.
    private var state: String = STATE_IDLE

    init {
        methodChannel.setMethodCallHandler(this)
        eventChannel.setStreamHandler(this)
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "getStatus" -> result.success(mapOf("state" to state))
            "startDiscovery" -> {
                val ephemeralId = call.argument<String>("ephemeralId")
                if (ephemeralId.isNullOrBlank()) {
                    result.error(
                        "INVALID_EPHEMERAL_ID",
                        "A non-empty rotating temporary identifier is required.",
                        null,
                    )
                    return
                }
                state = STATE_ACTIVE
                result.success(mapOf("state" to state))
            }
            "pauseDiscovery" -> {
                state = if (state == STATE_ACTIVE) STATE_PAUSED else state
                result.success(mapOf("state" to state))
            }
            "stopDiscovery" -> {
                state = STATE_IDLE
                result.success(mapOf("state" to state))
            }
            else -> result.notImplemented()
        }
    }

    override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
        eventSink = events
    }

    override fun onCancel(arguments: Any?) {
        eventSink = null
    }

    fun dispose() {
        methodChannel.setMethodCallHandler(null)
        eventChannel.setStreamHandler(null)
        eventSink = null
    }

    companion object {
        const val METHOD_CHANNEL = "com.nexora.app/ble"
        const val EVENT_CHANNEL = "com.nexora.app/ble/events"

        const val STATE_IDLE = "idle"
        const val STATE_ACTIVE = "active"
        const val STATE_PAUSED = "paused"
    }
}
