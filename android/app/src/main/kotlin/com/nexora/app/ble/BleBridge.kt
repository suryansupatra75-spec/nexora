package com.nexora.app.ble

import android.Manifest
import android.annotation.SuppressLint
import android.app.Activity
import android.bluetooth.BluetoothAdapter
import android.bluetooth.BluetoothManager
import android.bluetooth.le.AdvertiseCallback
import android.bluetooth.le.AdvertiseData
import android.bluetooth.le.AdvertiseSettings
import android.bluetooth.le.BluetoothLeAdvertiser
import android.bluetooth.le.BluetoothLeScanner
import android.bluetooth.le.ScanCallback
import android.bluetooth.le.ScanFilter
import android.bluetooth.le.ScanResult
import android.bluetooth.le.ScanSettings
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.os.ParcelUuid
import android.provider.Settings
import android.util.Log
import androidx.core.app.ActivityCompat
import androidx.core.content.ContextCompat
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale
import java.util.TimeZone
import java.util.UUID

/**
 * Isolated native Android BLE advertiser & scanner for NEXORA Living Network.
 *
 * Privacy invariants:
 *   - Discovery starts IDLE (OFF by default) per Rule 8.
 *   - Advertises ONLY a short rotating ephemeral token inside NEXORA's service data.
 *   - Never emits MAC addresses, names, emails, phones, or exact meter distances.
 */
class BleBridge(
    private val activity: Activity,
    messenger: BinaryMessenger,
) : MethodChannel.MethodCallHandler, EventChannel.StreamHandler {

    private val methodChannel = MethodChannel(messenger, METHOD_CHANNEL)
    private val eventChannel = EventChannel(messenger, EVENT_CHANNEL)
    private val mainHandler = Handler(Looper.getMainLooper())

    private var eventSink: EventChannel.EventSink? = null
    private var state: String = STATE_IDLE

    private var advertiser: BluetoothLeAdvertiser? = null
    private var scanner: BluetoothLeScanner? = null
    private var activeAdvertiseCallback: AdvertiseCallback? = null
    private var activeScanCallback: ScanCallback? = null

    private var pendingStartToken: String? = null
    private var pendingPermissionResult: MethodChannel.Result? = null

    init {
        methodChannel.setMethodCallHandler(this)
        eventChannel.setStreamHandler(this)
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "getStatus" -> result.success(mapOf("state" to resolveCurrentState()))
            "startDiscovery" -> handleStartDiscovery(call, result)
            "pauseDiscovery" -> {
                stopBleOperations()
                if (state == STATE_ACTIVE) state = STATE_PAUSED
                result.success(mapOf("state" to state))
            }
            "stopDiscovery" -> {
                stopBleOperations()
                state = STATE_IDLE
                result.success(mapOf("state" to state))
            }
            "openAppSettings" -> {
                val intent = Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS).apply {
                    data = Uri.fromParts("package", activity.packageName, null)
                }
                activity.startActivity(intent)
                result.success(true)
            }
            else -> result.notImplemented()
        }
    }

    fun onRequestPermissionsResult(
        requestCode: Int,
        grantResults: IntArray,
    ): Boolean {
        if (requestCode != REQUEST_BLE_PERMISSIONS) return false
        val pendingResult = pendingPermissionResult
        val pendingToken = pendingStartToken
        pendingPermissionResult = null
        pendingStartToken = null

        val allGranted = grantResults.isNotEmpty() &&
            grantResults.all { it == PackageManager.PERMISSION_GRANTED }

        if (!allGranted) {
            state = STATE_PERMISSION_DENIED
            pendingResult?.success(mapOf("state" to state))
            return true
        }

        if (pendingToken != null && pendingResult != null) {
            startBleWithPermissions(pendingToken, pendingResult)
        } else {
            pendingResult?.success(mapOf("state" to resolveCurrentState()))
        }
        return true
    }

    override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
        eventSink = events
    }

    override fun onCancel(arguments: Any?) {
        eventSink = null
    }

    fun dispose() {
        stopBleOperations()
        methodChannel.setMethodCallHandler(null)
        eventChannel.setStreamHandler(null)
        eventSink = null
        pendingPermissionResult = null
        pendingStartToken = null
    }

    private fun handleStartDiscovery(call: MethodCall, result: MethodChannel.Result) {
        val rawToken = call.argument<String>("ephemeralId")
            ?.trim()
            ?.lowercase(Locale.US)
            .orEmpty()
        if (!HEX_TOKEN_REGEX.matches(rawToken)) {
            result.error(
                "INVALID_EPHEMERAL_ID",
                "A 16-character hexadecimal rotating temporary identifier is required.",
                null,
            )
            return
        }

        val adapter = getBluetoothAdapter()
        if (adapter == null || !activity.packageManager.hasSystemFeature(PackageManager.FEATURE_BLUETOOTH_LE)) {
            state = STATE_UNSUPPORTED
            result.success(mapOf("state" to state))
            return
        }

        if (!hasRequiredPermissions()) {
            pendingPermissionResult?.error(
                "CANCELLED",
                "Superseded by a newer discovery request.",
                null,
            )
            pendingStartToken = rawToken
            pendingPermissionResult = result
            ActivityCompat.requestPermissions(
                activity,
                requiredPermissions(),
                REQUEST_BLE_PERMISSIONS,
            )
            return
        }

        startBleWithPermissions(rawToken, result)
    }

    @SuppressLint("MissingPermission")
    private fun startBleWithPermissions(token: String, result: MethodChannel.Result) {
        val adapter = getBluetoothAdapter()
        if (adapter == null) {
            state = STATE_UNSUPPORTED
            result.success(mapOf("state" to state))
            return
        }
        if (!adapter.isEnabled) {
            state = STATE_BLUETOOTH_OFF
            result.success(mapOf("state" to state))
            return
        }

        stopBleOperations()

        // 1. Start minimal BLE advertising with only the rotating token.
        val leAdvertiser = adapter.bluetoothLeAdvertiser
        if (leAdvertiser != null) {
            val advertiseSettings = AdvertiseSettings.Builder()
                .setAdvertiseMode(AdvertiseSettings.ADVERTISE_MODE_BALANCED)
                .setTxPowerLevel(AdvertiseSettings.ADVERTISE_TX_POWER_MEDIUM)
                .setConnectable(false)
                .build()

            val tokenBytes = decodeHexToken(token)
            val advertiseData = AdvertiseData.Builder()
                .setIncludeDeviceName(false)
                .setIncludeTxPowerLevel(false)
                .addServiceData(SERVICE_PARCEL_UUID, tokenBytes)
                .build()

            val scanResponseData = AdvertiseData.Builder()
                .setIncludeDeviceName(false)
                .setIncludeTxPowerLevel(false)
                .addServiceUuid(SERVICE_PARCEL_UUID)
                .build()

            val advertiseCallback = object : AdvertiseCallback() {
                override fun onStartFailure(errorCode: Int) {
                    Log.w(TAG, "BLE advertise failed with errorCode=$errorCode")
                }
            }

            advertiser = leAdvertiser
            activeAdvertiseCallback = advertiseCallback
            leAdvertiser.startAdvertising(
                advertiseSettings,
                advertiseData,
                scanResponseData,
                advertiseCallback,
            )
        }

        // 2. Start BLE scanning strictly scoped to NEXORA's service UUID.
        val leScanner = adapter.bluetoothLeScanner
        if (leScanner == null) {
            stopBleOperations()
            state = STATE_UNSUPPORTED
            result.success(mapOf("state" to state))
            return
        }

        // Match BOTH primary serviceData (instant on Android) and scanResponse serviceUuid.
        val uuidFilter = ScanFilter.Builder()
            .setServiceUuid(SERVICE_PARCEL_UUID)
            .build()
        val dataFilter = ScanFilter.Builder()
            .setServiceData(SERVICE_PARCEL_UUID, ByteArray(0), ByteArray(0))
            .build()

        val scanSettings = ScanSettings.Builder()
            .setScanMode(ScanSettings.SCAN_MODE_LOW_LATENCY)
            .build()

        val scanCallback = object : ScanCallback() {
            override fun onScanResult(callbackType: Int, scanResult: ScanResult) {
                emitSanitizedSignal(scanResult)
            }

            override fun onBatchScanResults(results: MutableList<ScanResult>) {
                for (item in results) {
                    emitSanitizedSignal(item)
                }
            }
        }

        scanner = leScanner
        activeScanCallback = scanCallback
        leScanner.startScan(listOf(uuidFilter, dataFilter), scanSettings, scanCallback)

        state = STATE_ACTIVE
        result.success(mapOf("state" to state))
    }

    @SuppressLint("MissingPermission")
    private fun stopBleOperations() {
        try {
            activeAdvertiseCallback?.let { advertiser?.stopAdvertising(it) }
        } catch (_: SecurityException) {
            // Permission may have been revoked while app was backgrounded.
        } finally {
            activeAdvertiseCallback = null
            advertiser = null
        }

        try {
            activeScanCallback?.let { scanner?.stopScan(it) }
        } catch (_: SecurityException) {
            // Permission may have been revoked while app was backgrounded.
        } finally {
            activeScanCallback = null
            scanner = null
        }
    }

    private fun emitSanitizedSignal(scanResult: ScanResult) {
        val bytes = scanResult.scanRecord?.getServiceData(SERVICE_PARCEL_UUID) ?: return
        if (bytes.size != TOKEN_BYTE_LENGTH) return

        val ephemeralId = encodeHexToken(bytes)

        val payload = mapOf(
            "ephemeralId" to ephemeralId,
            "seenAtIso" to utcNowIso(),
            // Never claim exact meter distance over BLE.
            "approxBand" to "nearby",
        )

        mainHandler.post { eventSink?.success(payload) }
    }

    private fun decodeHexToken(hex: String): ByteArray {
        val out = ByteArray(TOKEN_BYTE_LENGTH)
        for (i in 0 until TOKEN_BYTE_LENGTH) {
            val high = Character.digit(hex[i * 2], 16)
            val low = Character.digit(hex[i * 2 + 1], 16)
            out[i] = ((high shl 4) + low).toByte()
        }
        return out
    }

    private fun encodeHexToken(bytes: ByteArray): String {
        val sb = StringBuilder(bytes.size * 2)
        for (b in bytes) {
            sb.append(String.format(Locale.US, "%02x", b))
        }
        return sb.toString()
    }

    private fun resolveCurrentState(): String {
        val adapter = getBluetoothAdapter()
        if (adapter == null || !activity.packageManager.hasSystemFeature(PackageManager.FEATURE_BLUETOOTH_LE)) {
            return STATE_UNSUPPORTED
        }
        if (state == STATE_ACTIVE && (!hasRequiredPermissions() || !adapter.isEnabled)) {
            stopBleOperations()
            state = if (!hasRequiredPermissions()) STATE_PERMISSION_DENIED else STATE_BLUETOOTH_OFF
        }
        return state
    }

    private fun getBluetoothAdapter(): BluetoothAdapter? {
        val manager = activity.getSystemService(Context.BLUETOOTH_SERVICE) as? BluetoothManager
        return manager?.adapter
    }

    private fun requiredPermissions(): Array<String> {
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            arrayOf(
                Manifest.permission.BLUETOOTH_SCAN,
                Manifest.permission.BLUETOOTH_ADVERTISE,
                Manifest.permission.BLUETOOTH_CONNECT,
            )
        } else {
            arrayOf(
                Manifest.permission.BLUETOOTH,
                Manifest.permission.BLUETOOTH_ADMIN,
                Manifest.permission.ACCESS_FINE_LOCATION,
            )
        }
    }

    private fun hasRequiredPermissions(): Boolean {
        return requiredPermissions().all { permission ->
            ContextCompat.checkSelfPermission(activity, permission) ==
                PackageManager.PERMISSION_GRANTED
        }
    }

    private fun utcNowIso(): String {
        val formatter = SimpleDateFormat("yyyy-MM-dd'T'HH:mm:ss'Z'", Locale.US)
        formatter.timeZone = TimeZone.getTimeZone("UTC")
        return formatter.format(Date())
    }

    companion object {
        const val METHOD_CHANNEL = "com.nexora.app/ble"
        const val EVENT_CHANNEL = "com.nexora.app/ble/events"

        const val STATE_IDLE = "idle"
        const val STATE_ACTIVE = "active"
        const val STATE_PAUSED = "paused"
        const val STATE_UNSUPPORTED = "unsupported"
        const val STATE_PERMISSION_DENIED = "permission_denied"
        const val STATE_BLUETOOTH_OFF = "bluetooth_off"

        const val REQUEST_BLE_PERMISSIONS = 4201
        const val TOKEN_BYTE_LENGTH = 8
        const val TOKEN_HEX_LENGTH = 16
        private const val TAG = "NexoraBleBridge"
        private val HEX_TOKEN_REGEX = Regex("^[0-9a-f]{16}$")

        private val SERVICE_UUID: UUID = UUID.fromString("7e3a0001-6e65-786f-7261-000000000001")
        private val SERVICE_PARCEL_UUID: ParcelUuid = ParcelUuid(SERVICE_UUID)
    }
}
