package com.nexora.app.media

import android.Manifest
import android.annotation.SuppressLint
import android.bluetooth.BluetoothAdapter
import android.bluetooth.BluetoothDevice
import android.bluetooth.BluetoothManager
import android.content.Context
import android.content.pm.PackageManager
import android.os.Build
import android.os.Handler
import android.os.Looper
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.Closeable
import java.io.DataInputStream
import java.io.DataOutputStream
import java.io.IOException
import java.util.UUID
import java.util.concurrent.Executors

/**
 * A one-shot, user-initiated transfer, separate from BLE discovery and messages.
 * Pairing authenticates the selected phone, not its owner's NEXORA account.
 * Never treat received data as a verified account or connection.
 */
@SuppressLint("MissingPermission")
class OfflineExchange(context: Context, messenger: BinaryMessenger) {
    private companion object {
        val service = UUID.fromString("b8b273c1-3801-4d67-8dfc-76ae7738e764")
        const val READY = 0x4E585201 // NXR, protocol 1
        const val RECEIVED = 0x4E584101 // NXA, transport acknowledgement
        const val MAX_BYTES = 1024 * 1024
        const val TIMEOUT = 60_000L
    }

    private val app = context.applicationContext
    private val channel = MethodChannel(messenger, "com.nexora.app/exchange")
    private val main = Handler(Looper.getMainLooper())
    private val worker = Executors.newSingleThreadExecutor()
    private val closer = Executors.newSingleThreadExecutor()
    // Random picker handles last only until the next device list or selection.
    private val choices = mutableMapOf<String, BluetoothDevice>()
    private var active: Transfer? = null

    init {
        channel.setMethodCallHandler(::handle)
    }

    private fun handle(call: MethodCall, reply: MethodChannel.Result) {
        if (call.method == "cancel") {
            choices.clear()
            stop("cancelled", "Transfer cancelled.")
            reply.success(true)
            return
        }
        if (active != null) {
            reply.error("busy", "A transfer is already running.", null)
            return
        }
        try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S &&
                app.checkSelfPermission(Manifest.permission.BLUETOOTH_CONNECT) !=
                PackageManager.PERMISSION_GRANTED
            ) throw SecurityException()
            val adapter = (app.getSystemService(Context.BLUETOOTH_SERVICE) as? BluetoothManager)?.adapter
            if (adapter == null || !adapter.isEnabled) {
                reply.error("bluetooth_off", "Turn on Bluetooth on both phones.", null)
                return
            }
            when (call.method) {
                "devices" -> {
                    choices.clear()
                    val devices = adapter.bondedDevices.orEmpty()
                        .filter { it.type != BluetoothDevice.DEVICE_TYPE_LE }
                        .mapNotNull { device ->
                            val name = device.name?.filterNot { it.isISOControl() }?.trim()?.take(64)
                            if (name.isNullOrBlank() || BluetoothAdapter.checkBluetoothAddress(name.uppercase())) {
                                return@mapNotNull null
                            }
                            val handle = UUID.randomUUID().toString()
                            choices[handle] = device
                            mapOf("id" to handle, "name" to name)
                        }
                        .sortedBy { it.getValue("name") }
                    reply.success(devices)
                }
                "send", "receive" -> {
                    val peer = choices[call.argument<String>("id").orEmpty()]
                    val bytes = if (call.method == "send") call.argument<ByteArray>("bytes") else null
                    if (peer == null || peer.bondState != BluetoothDevice.BOND_BONDED) {
                        reply.error("unpaired", "Select a paired phone again.", null)
                        return
                    }
                    if (call.method == "send" && (bytes == null || bytes.size !in 1..MAX_BYTES)) {
                        reply.error("size", "Choose a smaller card (up to 1 MiB).", null)
                        return
                    }
                    choices.clear()
                    val transfer = Transfer(reply)
                    active = transfer
                    main.postDelayed(transfer.timeout, TIMEOUT)
                    worker.execute { transfer.run(adapter, peer, bytes) }
                }
                else -> reply.notImplemented()
            }
        } catch (_: SecurityException) {
            reply.error("permission", "Allow Nearby devices in Android settings.", null)
        } catch (_: Exception) {
            reply.error("unavailable", "Could not access paired phones.", null)
        }
    }

    private inner class Transfer(val reply: MethodChannel.Result) {
        val timeout = Runnable {
            if (active === this) stop("timeout", "Transfer timed out. Start Receive first.")
        }
        private var stopped = false
        private val resources = mutableListOf<Closeable>()

        // Cancel must also close sockets created while the worker was starting.
        private fun <T : Closeable> track(resource: T): T {
            synchronized(this) {
                if (!stopped) {
                    resources.add(resource)
                    return resource
                }
            }
            resource.close()
            throw IOException()
        }

        fun close() {
            val open = synchronized(this) {
                stopped = true
                resources.toList().also { resources.clear() }
            }
            open.asReversed().forEach { runCatching { it.close() } }
        }

        fun run(adapter: BluetoothAdapter, peer: BluetoothDevice, bytes: ByteArray?) {
            val result: Any? = try {
                if (bytes == null) receive(adapter, peer) else send(peer, bytes)
            } catch (_: Exception) {
                null
            } finally {
                close()
            }
            main.post {
                if (active !== this) return@post
                main.removeCallbacks(timeout)
                active = null
                if (result != null) reply.success(result)
                else reply.error("transfer", "Check pairing and start Receive before Send.", null)
            }
        }

        private fun send(peer: BluetoothDevice, bytes: ByteArray): Boolean {
            val socket = track(peer.createRfcommSocketToServiceRecord(service))
            socket.connect()
            val input = DataInputStream(socket.inputStream)
            check(input.readInt() == READY)
            check(peer.bondState == BluetoothDevice.BOND_BONDED)
            val output = DataOutputStream(socket.outputStream)
            output.writeInt(bytes.size)
            output.write(bytes)
            output.flush()
            check(input.readInt() == RECEIVED)
            return true
        }

        private fun receive(adapter: BluetoothAdapter, peer: BluetoothDevice): ByteArray {
            val server = track(adapter.listenUsingRfcommWithServiceRecord("NEXORA", service))
            val socket = track(server.accept())
            server.close()
            check(socket.remoteDevice == peer && peer.bondState == BluetoothDevice.BOND_BONDED)
            val output = DataOutputStream(socket.outputStream)
            output.writeInt(READY)
            output.flush()
            val input = DataInputStream(socket.inputStream)
            val size = input.readInt()
            require(size in 1..MAX_BYTES)
            val payload = ByteArray(size)
            input.readFully(payload)
            output.writeInt(RECEIVED)
            output.flush()
            return payload
        }
    }

    private fun stop(code: String, message: String) {
        val transfer = active ?: return
        active = null
        main.removeCallbacks(transfer.timeout)
        closer.execute { transfer.close() }
        transfer.reply.error(code, message, null)
    }

    fun dispose() {
        channel.setMethodCallHandler(null)
        choices.clear()
        stop("cancelled", "Transfer closed.")
        worker.shutdownNow()
        closer.shutdown()
    }
}
