package com.nexora.app.ble

import android.Manifest
import android.annotation.SuppressLint
import android.app.Activity
import android.bluetooth.BluetoothAdapter
import android.bluetooth.BluetoothDevice
import android.bluetooth.BluetoothGatt
import android.bluetooth.BluetoothGattCallback
import android.bluetooth.BluetoothGattCharacteristic
import android.bluetooth.BluetoothGattServer
import android.bluetooth.BluetoothGattServerCallback
import android.bluetooth.BluetoothGattService
import android.bluetooth.BluetoothManager
import android.bluetooth.BluetoothProfile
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
import org.json.JSONArray
import org.json.JSONObject
import java.nio.charset.StandardCharsets
import java.text.SimpleDateFormat
import java.util.ArrayDeque
import java.util.Date
import java.util.Locale
import java.util.TimeZone
import java.util.UUID

/**
 * Isolated native Android BLE advertiser, scanner, and opt-in read-only GATT
 * public-preview server/client for NEXORA Living Network.
 *
 * Privacy invariants:
 *   - Discovery starts IDLE (OFF by default) per Rule 8.
 *   - Primary advertisement broadcasts ONLY a raw 8-byte rotating hex token.
 *   - Read-only GATT preview returns ONLY opted-in { n, h, s } public preview
 *     (displayName, short headline, top 3 skills) while discovery is ACTIVE.
 *   - Never emits MAC addresses, emails, phones, permanent IDs, or distances.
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
    private var gattServer: BluetoothGattServer? = null
    private var activeClientGatt: BluetoothGatt? = null
    private var activeAdvertiseCallback: AdvertiseCallback? = null
    private var activeScanCallback: ScanCallback? = null

    private var localPreviewBytes: ByteArray = ByteArray(0)
    private val fetchQueue = ArrayDeque<Pair<BluetoothDevice, String>>()
    private val lastFetchedMs = HashMap<String, Long>()
    private var isFetching = false

    private var pendingStartToken: String? = null
    private var pendingStartPreview: ByteArray = ByteArray(0)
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
                lastFetchedMs.clear()
                state = STATE_IDLE
                result.success(mapOf("state" to state))
            }
            "updatePublicPreview" -> {
                val previewMap = call.argument<Map<*, *>>("publicPreview")
                localPreviewBytes = encodePublicPreview(previewMap)
                result.success(true)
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
        val pendingPreview = pendingStartPreview
        pendingPermissionResult = null
        pendingStartToken = null
        pendingStartPreview = ByteArray(0)

        val allGranted = grantResults.isNotEmpty() &&
            grantResults.all { it == PackageManager.PERMISSION_GRANTED }

        if (!allGranted) {
            state = STATE_PERMISSION_DENIED
            pendingResult?.success(mapOf("state" to state))
            return true
        }

        if (pendingToken != null && pendingResult != null) {
            startBleWithPermissions(pendingToken, pendingPreview, pendingResult)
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
        pendingStartPreview = ByteArray(0)
    }

    private fun handleStartDiscovery(call: MethodCall, result: MethodChannel.Result) {
        val normalizedToken = call.argument<String>("ephemeralId")
            ?.trim()
            ?.lowercase(Locale.US)
            .orEmpty()
        if (!HEX_TOKEN_REGEX.matches(normalizedToken)) {
            result.error(
                "INVALID_EPHEMERAL_ID",
                "A 16-character lowercase hex temporary identifier is required.",
                null,
            )
            return
        }

        val previewMap = call.argument<Map<*, *>>("publicPreview")
        val previewBytes = encodePublicPreview(previewMap)

        val adapter = getBluetoothAdapter()
        if (adapter == null || !activity.packageManager.hasSystemFeature(PackageManager.FEATURE_BLUETOOTH_LE)) {
            state = STATE_UNSUPPORTED
            result.success(mapOf("state" to state))
            return
        }

        if (!hasRequiredPermissions()) {
            pendingPermissionResult?.error(
                "CANCELLED",
                "Replaced by a newer discovery request.",
                null,
            )
            pendingStartToken = normalizedToken
            pendingStartPreview = previewBytes
            pendingPermissionResult = result
            ActivityCompat.requestPermissions(
                activity,
                requiredPermissions(),
                REQUEST_BLE_PERMISSIONS,
            )
            return
        }

        startBleWithPermissions(normalizedToken, previewBytes, result)
    }

    @SuppressLint("MissingPermission")
    private fun startBleWithPermissions(
        token: String,
        previewBytes: ByteArray,
        result: MethodChannel.Result,
    ) {
        val manager = activity.getSystemService(Context.BLUETOOTH_SERVICE) as? BluetoothManager
        val adapter = manager?.adapter
        if (manager == null || adapter == null) {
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
        localPreviewBytes = previewBytes

        // 1. Start read-only GATT server for opt-in peer preview reads.
        if (localPreviewBytes.isNotEmpty()) {
            startGattServer(manager)
        }

        // 2. Start balanced connectable advertising carrying ONLY the 8-byte token.
        val leAdvertiser = adapter.bluetoothLeAdvertiser
        if (leAdvertiser != null) {
            val advertiseSettings = AdvertiseSettings.Builder()
                .setAdvertiseMode(AdvertiseSettings.ADVERTISE_MODE_BALANCED)
                .setTxPowerLevel(AdvertiseSettings.ADVERTISE_TX_POWER_MEDIUM)
                .setConnectable(localPreviewBytes.isNotEmpty())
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

        // 3. Start fast foreground BLE scan matching primary serviceData & UUID.
        val leScanner = adapter.bluetoothLeScanner
        if (leScanner == null) {
            stopBleOperations()
            state = STATE_UNSUPPORTED
            result.success(mapOf("state" to state))
            return
        }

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
                handleScanResult(scanResult)
            }

            override fun onBatchScanResults(results: MutableList<ScanResult>) {
                for (item in results) {
                    handleScanResult(item)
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
    private fun startGattServer(manager: BluetoothManager) {
        try {
            val server = manager.openGattServer(activity, object : BluetoothGattServerCallback() {
                override fun onCharacteristicReadRequest(
                    device: BluetoothDevice,
                    requestId: Int,
                    offset: Int,
                    characteristic: BluetoothGattCharacteristic,
                ) {
                    if (characteristic.uuid != PREVIEW_CHAR_UUID) {
                        gattServer?.sendResponse(
                            device,
                            requestId,
                            BluetoothGatt.GATT_FAILURE,
                            offset,
                            null,
                        )
                        return
                    }
                    val data = localPreviewBytes
                    val slice = if (offset >= data.size) {
                        ByteArray(0)
                    } else {
                        data.copyOfRange(offset, data.size)
                    }
                    gattServer?.sendResponse(
                        device,
                        requestId,
                        BluetoothGatt.GATT_SUCCESS,
                        offset,
                        slice,
                    )
                }
            }) ?: return

            val service = BluetoothGattService(
                SERVICE_UUID,
                BluetoothGattService.SERVICE_TYPE_PRIMARY,
            )
            val characteristic = BluetoothGattCharacteristic(
                PREVIEW_CHAR_UUID,
                BluetoothGattCharacteristic.PROPERTY_READ,
                BluetoothGattCharacteristic.PERMISSION_READ,
            )
            service.addCharacteristic(characteristic)
            server.addService(service)
            gattServer = server
        } catch (e: SecurityException) {
            Log.w(TAG, "Unable to open GATT server: ${e.message}")
        }
    }

    private fun handleScanResult(scanResult: ScanResult) {
        val bytes = scanResult.scanRecord?.getServiceData(SERVICE_PARCEL_UUID) ?: return
        if (bytes.size != TOKEN_BYTE_LENGTH) return

        val ephemeralId = encodeHexToken(bytes)
        // Emit base signal immediately so UI detects the device fast.
        mainHandler.post {
            eventSink?.success(
                mapOf(
                    "ephemeralId" to ephemeralId,
                    "seenAtIso" to utcNowIso(),
                    "approxBand" to "nearby",
                ),
            )
        }

        // Queue throttled read-only GATT preview fetch (max once per 60s per token).
        val now = System.currentTimeMillis()
        val last = lastFetchedMs[ephemeralId] ?: 0L
        if (now - last < FETCH_COOLDOWN_MS) return
        lastFetchedMs[ephemeralId] = now

        val device = scanResult.device ?: return
        mainHandler.post {
            fetchQueue.addLast(Pair(device, ephemeralId))
            processNextFetch()
        }
    }

    @SuppressLint("MissingPermission")
    private fun processNextFetch() {
        if (isFetching || state != STATE_ACTIVE) return
        val next = fetchQueue.pollFirst() ?: return
        val (device, ephemeralId) = next
        if (!hasRequiredPermissions()) return

        isFetching = true
        try {
            val gattCallback = object : BluetoothGattCallback() {
                override fun onConnectionStateChange(
                    gatt: BluetoothGatt,
                    status: Int,
                    newState: Int,
                ) {
                    if (newState == BluetoothProfile.STATE_CONNECTED &&
                        status == BluetoothGatt.GATT_SUCCESS
                    ) {
                        if (!gatt.requestMtu(512)) {
                            gatt.discoverServices()
                        }
                    } else if (newState == BluetoothProfile.STATE_DISCONNECTED ||
                        status != BluetoothGatt.GATT_SUCCESS
                    ) {
                        finishGattFetch(gatt)
                    }
                }

                override fun onMtuChanged(
                    gatt: BluetoothGatt,
                    mtu: Int,
                    status: Int,
                ) {
                    gatt.discoverServices()
                }

                override fun onServicesDiscovered(gatt: BluetoothGatt, status: Int) {
                    if (status != BluetoothGatt.GATT_SUCCESS) {
                        finishGattFetch(gatt)
                        return
                    }
                    val char = gatt.getService(SERVICE_UUID)
                        ?.getCharacteristic(PREVIEW_CHAR_UUID)
                    if (char == null || !gatt.readCharacteristic(char)) {
                        finishGattFetch(gatt)
                    }
                }

                @Deprecated("Deprecated in Java")
                override fun onCharacteristicRead(
                    gatt: BluetoothGatt,
                    characteristic: BluetoothGattCharacteristic,
                    status: Int,
                ) {
                    if (status == BluetoothGatt.GATT_SUCCESS &&
                        characteristic.uuid == PREVIEW_CHAR_UUID
                    ) {
                        emitPreviewFromBytes(ephemeralId, characteristic.value)
                    }
                    finishGattFetch(gatt)
                }

                override fun onCharacteristicRead(
                    gatt: BluetoothGatt,
                    characteristic: BluetoothGattCharacteristic,
                    value: ByteArray,
                    status: Int,
                ) {
                    if (status == BluetoothGatt.GATT_SUCCESS &&
                        characteristic.uuid == PREVIEW_CHAR_UUID
                    ) {
                        emitPreviewFromBytes(ephemeralId, value)
                    }
                    finishGattFetch(gatt)
                }
            }

            activeClientGatt = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                device.connectGatt(
                    activity,
                    false,
                    gattCallback,
                    BluetoothDevice.TRANSPORT_LE,
                )
            } else {
                device.connectGatt(activity, false, gattCallback)
            }

            // Timeout safeguard so a dropped handshake never blocks the queue.
            mainHandler.postDelayed({
                if (isFetching) {
                    activeClientGatt?.let { finishGattFetch(it) }
                }
            }, GATT_TIMEOUT_MS)
        } catch (e: SecurityException) {
            isFetching = false
            Log.w(TAG, "GATT read skipped: ${e.message}")
        }
    }

    @SuppressLint("MissingPermission")
    private fun finishGattFetch(gatt: BluetoothGatt) {
        try {
            gatt.disconnect()
            gatt.close()
        } catch (_: Exception) {
        }
        mainHandler.post {
            if (activeClientGatt === gatt) activeClientGatt = null
            isFetching = false
            processNextFetch()
        }
    }

    private fun emitPreviewFromBytes(ephemeralId: String, bytes: ByteArray?) {
        if (bytes == null || bytes.isEmpty() || bytes.size > MAX_PREVIEW_BYTES) return
        try {
            val obj = JSONObject(String(bytes, StandardCharsets.UTF_8))
            val name = obj.optString("n", "").trim().take(48)
            if (name.isEmpty()) return
            val headline = obj.optString("h", "").trim().take(80)
            val bio = obj.optString("b", "").trim().take(160)
            val roleLabel = obj.optString("r", "").trim().take(40)
            val statusLabel = obj.optString("st", "").trim().take(24)
            val availabilityTag = obj.optString("a", "").trim().take(32)
            val handle = obj.optString("u", "").trim().take(32)
            val skills = readStringList(obj.optJSONArray("s"), 4, 24)
            val interests = readStringList(obj.optJSONArray("i"), 4, 24)

            val payload = mapOf(
                "ephemeralId" to ephemeralId,
                "seenAtIso" to utcNowIso(),
                "approxBand" to "nearby",
                "displayName" to name,
                "headline" to headline,
                "bio" to bio,
                "roleLabel" to roleLabel,
                "statusLabel" to statusLabel,
                "availabilityTag" to availabilityTag,
                "handle" to handle,
                "skills" to skills,
                "interests" to interests,
            )
            mainHandler.post { eventSink?.success(payload) }
        } catch (_: Exception) {
            // Ignore malformed peer payloads safely.
        }
    }

    private fun readStringList(
        array: JSONArray?,
        maxItems: Int,
        maxLen: Int,
    ): List<String> {
        if (array == null) return emptyList()
        val result = mutableListOf<String>()
        for (idx in 0 until minOf(array.length(), maxItems)) {
            val value = array.optString(idx, "").trim().take(maxLen)
            if (value.isNotEmpty()) result.add(value)
        }
        return result
    }

    private fun encodePublicPreview(previewMap: Map<*, *>?): ByteArray {
        if (previewMap == null) return ByteArray(0)
        val name = (previewMap["displayName"] as? String)?.trim().orEmpty().take(48)
        if (name.isEmpty()) return ByteArray(0)
        val headline = (previewMap["headline"] as? String)?.trim().orEmpty().take(80)
        val bio = (previewMap["bio"] as? String)?.trim().orEmpty().take(160)
        val roleLabel = (previewMap["roleLabel"] as? String)?.trim().orEmpty().take(40)
        val statusLabel = (previewMap["statusLabel"] as? String)?.trim().orEmpty().take(24)
        val availabilityTag =
            (previewMap["availabilityTag"] as? String)?.trim().orEmpty().take(32)
        val handle = (previewMap["handle"] as? String)?.trim().orEmpty().take(32)
        val skillsJson = encodeStringList(previewMap["skills"], 4, 24)
        val interestsJson = encodeStringList(previewMap["interests"], 4, 24)

        val fullBytes = buildPreviewBytes(
            name,
            headline,
            bio,
            roleLabel,
            statusLabel,
            availabilityTag,
            handle,
            skillsJson,
            interestsJson,
        )
        if (fullBytes.size <= MAX_PREVIEW_BYTES) return fullBytes

        // Gracefully shed optional fields so name/headline still arrive over BLE.
        val candidates = listOf(
            buildPreviewBytes(
                name, headline, bio.take(80), roleLabel, statusLabel,
                availabilityTag, handle, skillsJson, interestsJson,
            ),
            buildPreviewBytes(
                name, headline, "", roleLabel, statusLabel,
                availabilityTag, handle, skillsJson, JSONArray(),
            ),
            buildPreviewBytes(
                name, headline, "", roleLabel, statusLabel,
                "", "", encodeStringList(previewMap["skills"], 2, 24), JSONArray(),
            ),
            buildPreviewBytes(
                name, headline, "", "", "", "", "", JSONArray(), JSONArray(),
            ),
            buildPreviewBytes(
                name, "", "", "", "", "", "", JSONArray(), JSONArray(),
            ),
        )
        return candidates.firstOrNull { it.size <= MAX_PREVIEW_BYTES } ?: ByteArray(0)
    }

    private fun buildPreviewBytes(
        name: String,
        headline: String,
        bio: String,
        roleLabel: String,
        statusLabel: String,
        availabilityTag: String,
        handle: String,
        skillsJson: JSONArray,
        interestsJson: JSONArray,
    ): ByteArray {
        val obj = JSONObject().apply {
            put("n", name)
            if (headline.isNotEmpty()) put("h", headline)
            if (bio.isNotEmpty()) put("b", bio)
            if (roleLabel.isNotEmpty()) put("r", roleLabel)
            if (statusLabel.isNotEmpty()) put("st", statusLabel)
            if (availabilityTag.isNotEmpty()) put("a", availabilityTag)
            if (handle.isNotEmpty()) put("u", handle)
            if (skillsJson.length() > 0) put("s", skillsJson)
            if (interestsJson.length() > 0) put("i", interestsJson)
        }
        return obj.toString().toByteArray(StandardCharsets.UTF_8)
    }

    private fun encodeStringList(raw: Any?, maxItems: Int, maxLen: Int): JSONArray {
        val out = JSONArray()
        (raw as? List<*>)?.take(maxItems)?.forEach { item ->
            val s = (item as? String)?.trim().orEmpty().take(maxLen)
            if (s.isNotEmpty()) out.put(s)
        }
        return out
    }

    @SuppressLint("MissingPermission")
    private fun stopBleOperations() {
        fetchQueue.clear()
        isFetching = false
        try {
            activeClientGatt?.disconnect()
            activeClientGatt?.close()
        } catch (_: Exception) {
        } finally {
            activeClientGatt = null
        }

        try {
            activeAdvertiseCallback?.let { advertiser?.stopAdvertising(it) }
        } catch (_: SecurityException) {
        } finally {
            activeAdvertiseCallback = null
            advertiser = null
        }

        try {
            activeScanCallback?.let { scanner?.stopScan(it) }
        } catch (_: SecurityException) {
        } finally {
            activeScanCallback = null
            scanner = null
        }

        try {
            gattServer?.clearServices()
            gattServer?.close()
        } catch (_: Exception) {
        } finally {
            gattServer = null
        }
    }

    private fun decodeHexToken(hex: String): ByteArray {
        return ByteArray(TOKEN_BYTE_LENGTH) { i ->
            hex.substring(i * 2, i * 2 + 2).toInt(16).toByte()
        }
    }

    private fun encodeHexToken(bytes: ByteArray): String {
        val sb = StringBuilder(bytes.size * 2)
        for (b in bytes) {
            sb.append(String.format(Locale.US, "%02x", b.toInt() and 0xFF))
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
        const val MAX_PREVIEW_BYTES = 480
        const val FETCH_COOLDOWN_MS = 60_000L
        const val GATT_TIMEOUT_MS = 6_000L
        private const val TAG = "NexoraBleBridge"
        private val HEX_TOKEN_REGEX = Regex("^[0-9a-f]{16}$")

        private val SERVICE_UUID: UUID = UUID.fromString("7e3a0001-6e65-786f-7261-000000000001")
        private val PREVIEW_CHAR_UUID: UUID = UUID.fromString("7e3a0002-6e65-786f-7261-000000000001")
        private val SERVICE_PARCEL_UUID: ParcelUuid = ParcelUuid(SERVICE_UUID)
    }
}
