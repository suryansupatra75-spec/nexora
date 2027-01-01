package com.nexora.app.media

import android.Manifest
import android.app.Activity
import android.app.AlertDialog
import android.content.pm.PackageManager
import android.os.Build
import android.os.Handler
import android.os.Looper
import com.google.android.gms.nearby.Nearby
import com.google.android.gms.nearby.connection.*
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel
import java.nio.ByteBuffer
import java.security.MessageDigest

/** A single authenticated, bidirectional Nearby session for a fresh BLE handshake.
 * Discovery hints are public. The human comparison authenticates the encrypted link.
 */
class OfflineExchange(
    private val activity: Activity,
    messenger: BinaryMessenger,
    private val localToken: (String) -> String?,
) {
    private companion object {
        const val PERMISSION = 6503
        const val MAX = 1024 * 1024
        const val PART = 28 * 1024
        const val ACK = -1
        val tokenPattern = Regex("[0-9a-f]{16}")
    }

    private val channel = MethodChannel(messenger, "com.nexora.app/exchange")
    private val main = Handler(Looper.getMainLooper())
    private val client by lazy { Nearby.getConnectionsClient(activity) }
    private var current: Session? = null

    init {
        channel.setMethodCallHandler { call, reply ->
            when (call.method) {
                "cancel" -> {
                    current?.end("cancelled")
                    reply.success(true)
                }
                "sync" -> {
                    val peer = call.argument<String>("peer").orEmpty()
                    val local = localToken(peer)
                    val bytes = call.argument<ByteArray>("bytes")
                    if (current != null || local == null || !tokenPattern.matches(peer) ||
                        bytes == null || bytes.size !in 1..MAX) {
                        reply.error("unavailable", "No live handshake", null)
                    } else {
                        val session = Session(local, peer, call.argument<String>("name").orEmpty().take(48), bytes, reply)
                        current = session
                        main.postDelayed(session.expire, 90000)
                        try {
                            val needed = missing()
                            if (needed.isEmpty()) session.start()
                            else activity.requestPermissions(needed, PERMISSION)
                        } catch (_: Exception) { session.end("unavailable") }
                    }
                }
                else -> reply.notImplemented()
            }
        }
    }

    private fun missing(): Array<String> {
        val permissions = if (Build.VERSION.SDK_INT >= 33) {
            listOf(Manifest.permission.NEARBY_WIFI_DEVICES)
        } else listOf(Manifest.permission.ACCESS_COARSE_LOCATION, Manifest.permission.ACCESS_FINE_LOCATION)
        return permissions.filter { activity.checkSelfPermission(it) != PackageManager.PERMISSION_GRANTED }.toTypedArray()
    }

    fun permissions(code: Int): Boolean {
        if (code != PERMISSION) return false
        current?.let {
            if (missing().isEmpty()) it.start() else it.end("permission")
        }
        return true
    }

    private inner class Session(
        val local: String,
        val peer: String,
        val name: String,
        val outgoing: ByteArray,
        val reply: MethodChannel.Result,
    ) {
        val expire = Runnable { end("timeout") }
        private val host = local < peer
        private val pair = if (host) local + peer else peer + local
        private val hint = MessageDigest.getInstance("SHA-256").digest(pair.toByteArray())
            .take(12).joinToString("") { "%02x".format(it) }
        private val service = "com.nexora.app.sync.v1"
        private var endpoint: String? = null
        private var dialog: AlertDialog? = null
        private var verified = false
        private var connected = false
        private var remoteDone = false
        private var localDone = false
        private var finished = false
        private val parts = mutableMapOf<Int, ByteArray>()
        private var size = 0
        private var incoming: ByteArray? = null
        private val active get() = current === this

        fun start() {
            if (!active || localToken(peer) != local) return end("cancelled")
            try {
                if (host) {
                    client.startAdvertising(hint, service, lifecycle,
                        AdvertisingOptions.Builder().setStrategy(Strategy.P2P_POINT_TO_POINT).build())
                        .addOnFailureListener { end("unavailable") }
                } else {
                    client.startDiscovery(service, discovery,
                        DiscoveryOptions.Builder().setStrategy(Strategy.P2P_POINT_TO_POINT).build())
                        .addOnFailureListener { end("unavailable") }
                }
            } catch (_: Exception) { end("unavailable") }
        }

        private val discovery = object : EndpointDiscoveryCallback() {
            override fun onEndpointFound(id: String, info: DiscoveredEndpointInfo) {
                if (!active || endpoint != null || info.endpointName != hint || info.serviceId != service) return
                endpoint = id
                client.stopDiscovery()
                client.requestConnection(hint, id, lifecycle).addOnFailureListener { end("unavailable") }
            }
            override fun onEndpointLost(id: String) {}
        }

        private val lifecycle = object : ConnectionLifecycleCallback() {
            override fun onConnectionInitiated(id: String, info: ConnectionInfo) {
                if (!active) return
                if (info.endpointName != hint || info.isIncomingConnection != host ||
                    (endpoint != null && endpoint != id) || dialog != null || verified) {
                    client.rejectConnection(id)
                    return
                }
                endpoint = id
                client.stopAdvertising()
                val digits = info.authenticationDigits
                if (digits.isNullOrBlank() || activity.isFinishing || activity.isDestroyed ||
                    !activity.hasWindowFocus()) return end("cancelled")
                dialog = AlertDialog.Builder(activity)
                    .setTitle("Digital handshake · $digits")
                    .setMessage("Check that $name sees the same code. Confirm to sync visible profile details, your photo and up to 3 recent photo posts on both phones.")
                    .setNegativeButton("Cancel") { _, _ -> end("cancelled") }
                    .setOnCancelListener { end("cancelled") }
                    .setPositiveButton("Codes match") { _, _ ->
                        if (active && localToken(peer) == local) {
                            verified = true
                            client.acceptConnection(id, payloads).addOnFailureListener { end("unavailable") }
                        } else end("cancelled")
                    }.show()
            }
            override fun onConnectionResult(id: String, result: ConnectionResolution) {
                if (!active || id != endpoint) return
                if (!verified || !result.status.isSuccess || localToken(peer) != local) return end("cancelled")
                connected = true
                sendPart(0)
            }
            override fun onDisconnected(id: String) {
                if (active && id == endpoint) end(if (finished) null else "interrupted")
            }
        }

        private fun sendPart(offset: Int) {
            if (!active || offset >= outgoing.size) return
            if (!verified || !connected || localToken(peer) != local) return end("cancelled")
            val length = minOf(PART, outgoing.size - offset)
            val frame = ByteBuffer.allocate(8 + length).putInt(outgoing.size).putInt(offset)
                .put(outgoing, offset, length).array()
            client.sendPayload(endpoint!!, Payload.fromBytes(frame))
                .addOnSuccessListener { sendPart(offset + length) }
                .addOnFailureListener { end("interrupted") }
        }

        private val payloads = object : PayloadCallback() {
            override fun onPayloadReceived(id: String, payload: Payload) {
                if (!active || endpoint != id || !verified || finished) return
                if (payload.type != Payload.Type.BYTES) {
                    client.cancelPayload(payload.id)
                    return end("invalid")
                }
                val bytes = payload.asBytes() ?: return end("invalid")
                if (bytes.size !in 8..(8 + PART)) return end("invalid")
                val input = ByteBuffer.wrap(bytes)
                val total = input.int
                val offset = input.int
                if (total == ACK && offset == outgoing.size && bytes.size == 8) {
                    remoteDone = true
                    complete()
                    return
                }
                if (total !in 1..MAX || (size != 0 && size != total) ||
                    offset !in 0 until total || offset % PART != 0 ||
                    input.remaining() != minOf(PART, total - offset)) return end("invalid")
                if (incoming != null || parts.containsKey(offset)) return
                size = total
                parts[offset] = bytes.copyOfRange(8, bytes.size)
                if (parts.size == (total + PART - 1) / PART) {
                    val bundle = ByteArray(total)
                    for ((at, chunk) in parts) chunk.copyInto(bundle, at)
                    incoming = bundle
                    parts.clear()
                    val ack = ByteBuffer.allocate(8).putInt(ACK).putInt(total).array()
                    client.sendPayload(id, Payload.fromBytes(ack))
                        .addOnSuccessListener { localDone = true; complete() }
                        .addOnFailureListener { end("interrupted") }
                }
            }
            override fun onPayloadTransferUpdate(id: String, update: PayloadTransferUpdate) {
                if (active && endpoint == id && !finished &&
                    (update.status == PayloadTransferUpdate.Status.FAILURE ||
                        update.status == PayloadTransferUpdate.Status.CANCELED)) end("interrupted")
            }
        }

        private fun complete() {
            if (active && remoteDone && localDone && incoming != null && !finished) {
                finished = true
                main.postDelayed({ end(null) }, 900)
            }
        }

        fun end(error: String?) {
            if (!active) return
            current = null
            main.removeCallbacks(expire)
            dialog?.dismiss()
            runCatching {
                client.stopDiscovery()
                client.stopAdvertising()
                client.stopAllEndpoints()
            }
            if (error == null && finished && localToken(peer) == local) reply.success(incoming)
            else reply.error(error ?: "cancelled", "Nearby sync ended", null)
        }
    }

    fun dispose() {
        current?.end("cancelled")
        channel.setMethodCallHandler(null)
    }
}
