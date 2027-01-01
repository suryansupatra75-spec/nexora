package com.nexora.app.ble

import android.Manifest
import android.annotation.SuppressLint
import android.app.Activity
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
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
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.Matrix
import android.media.ExifInterface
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
import java.io.ByteArrayOutputStream
import java.io.File
import java.nio.charset.StandardCharsets
import java.security.SecureRandom
import java.text.SimpleDateFormat
import java.util.ArrayDeque
import java.util.Date
import java.util.Locale
import java.util.TimeZone
import java.util.UUID
import java.util.concurrent.ConcurrentHashMap
import java.util.concurrent.atomic.AtomicBoolean
import java.util.concurrent.atomic.AtomicInteger

/**
 * Isolated native Android BLE advertiser, scanner, and opt-in GATT server/client
 * for NEXORA Living Network.
 *
 * Privacy invariants:
 *   - Discovery starts IDLE (OFF by default) per Rule 8.
 *   - Primary advertisement broadcasts ONLY a raw 8-byte rotating hex token.
 *   - GATT preview/avatar/actions operate ONLY while discovery is ACTIVE.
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
    @Volatile
    private var activeClientGatt: BluetoothGatt? = null
    private var activeTimeoutRunnable: Runnable? = null
    private var rotationRunnable: Runnable? = null
    private var restartAdvertiseRunnable: Runnable? = null
    private var activeAdvertiseCallback: AdvertiseCallback? = null
    private var activeScanCallback: ScanCallback? = null

    private val secureRandom = SecureRandom()
    private val notifIdCounter = AtomicInteger(1)
    private val pendingRetryActions = mutableListOf<Pair<Runnable, PendingActionWrite>>()
    @Volatile
    private var localEphemeralId: String = ""
    @Volatile
    private var localPreviewBytes: ByteArray = ByteArray(0)
    @Volatile
    private var localAvatarBytes: ByteArray = ByteArray(0)
    // Main-thread only. The public GATT image is a tiny WebP, while the
    // authenticated exchange expects JPEG and can carry a larger portrait.
    private var syncPortrait = ByteArray(0)
    @Volatile
    private var blockedNames: Set<String> = emptySet()

    private val deviceByToken = ConcurrentHashMap<String, BluetoothDevice>()
    private val fetchQueue = ArrayDeque<Pair<BluetoothDevice, String>>()
    private val actionQueue = ArrayDeque<PendingActionWrite>()
    private val lastSuccessMs = ConcurrentHashMap<String, Long>()
    private val lastAttemptMs = ConcurrentHashMap<String, Long>()
    private val localAvatarGen = AtomicInteger(0)
    private var isFetching = false
    private var activeAction: PendingActionWrite? = null

    private var pendingStartToken: String? = null
    private var pendingStartPreview: ByteArray = ByteArray(0)
    private var pendingPermissionResult: MethodChannel.Result? = null
    private var pendingOpenTab: String? = null

    private data class PendingActionWrite(
        val device: BluetoothDevice,
        val payloadBytes: ByteArray,
        val retried: Boolean = false,
        val onDone: (String) -> Unit,
    )

    init {
        methodChannel.setMethodCallHandler(this)
        eventChannel.setStreamHandler(this)
    }

    fun syncToken(peer: String): String? =
        localEphemeralId.takeIf {
            state == STATE_ACTIVE && localPreviewBytes.isNotEmpty() &&
                deviceByToken.containsKey(peer) && it != peer && HEX_TOKEN_REGEX.matches(it)
        }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "autoSyncAvatar" -> result.success(
                if (state == STATE_ACTIVE && localPreviewBytes.isNotEmpty()) syncPortrait else null
            )
            "getStatus" -> result.success(mapOf("state" to resolveCurrentState()))
            "startDiscovery" -> handleStartDiscovery(call, result)
            "pauseDiscovery" -> {
                stopBleOperations()
                lastSuccessMs.clear()
                lastAttemptMs.clear()
                deviceByToken.clear()
                if (state == STATE_ACTIVE) state = STATE_PAUSED
                result.success(mapOf("state" to state))
            }
            "stopDiscovery" -> {
                stopBleOperations()
                lastSuccessMs.clear()
                lastAttemptMs.clear()
                deviceByToken.clear()
                state = STATE_IDLE
                result.success(mapOf("state" to state))
            }
            "refreshPreviews" -> {
                if (state == STATE_ACTIVE && hasRequiredPermissions()) {
                    val tokens = call.argument<List<String>>("tokens").orEmpty()
                    val now = System.currentTimeMillis()
                    for (token in tokens.distinct().take(12)) {
                        val device = deviceByToken[token] ?: continue
                        if (now - (lastAttemptMs[token] ?: 0L) < FETCH_RETRY_COOLDOWN_MS) continue
                        if (fetchQueue.any { it.second == token }) continue
                        lastAttemptMs[token] = now
                        fetchQueue.addLast(Pair(device, token))
                    }
                    processNextWork()
                }
                result.success(true)
            }
            "clearPeerAvatars" -> {
                Thread {
                    clearPeerAvatarsDir()
                    mainHandler.post { result.success(true) }
                }.start()
            }
            "updatePublicPreview" -> {
                val previewMap = call.argument<Map<*, *>>("publicPreview")
                localPreviewBytes = encodePublicPreview(previewMap)
                result.success(true)
            }
            "updateLocalAvatar" -> {
                val avatarPath = call.argument<String>("avatarPath")
                val gen = localAvatarGen.incrementAndGet()
                localAvatarBytes = ByteArray(0)
                syncPortrait = ByteArray(0)
                Thread {
                    val portrait = ByteArrayOutputStream()
                    val compressed = compressAvatarThumbnail(avatarPath, portrait)
                    mainHandler.post {
                        if (gen == localAvatarGen.get()) {
                            localAvatarBytes = compressed
                            syncPortrait = portrait.toByteArray()
                            Log.i(TAG, "Local BLE avatar ready: ${compressed.size} bytes")
                        }
                        result.success(compressed.isNotEmpty())
                    }
                }.start()
            }
            "updateBlockedNames" -> {
                val rawList = call.argument<List<*>>("names") ?: emptyList<Any>()
                blockedNames = rawList
                    .mapNotNull { (it as? String)?.trim()?.lowercase(Locale.US) }
                    .filter { it.isNotEmpty() }
                    .toSet()
                result.success(true)
            }
            "sendPeerAction" -> handleSendPeerAction(call, result)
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
        val pending = pendingOpenTab
        if (!pending.isNullOrEmpty()) {
            pendingOpenTab = null
            mainHandler.post {
                val activeSink = eventSink ?: run {
                    pendingOpenTab = pending
                    return@post
                }
                activeSink.success(mapOf("eventType" to "navigate", "tab" to pending))
            }
        }
    }

    fun handleLaunchIntent(intent: Intent?) {
        val tab = intent?.getStringExtra(EXTRA_OPEN_TAB)?.trim().orEmpty()
        if (tab.isEmpty()) return
        intent?.removeExtra(EXTRA_OPEN_TAB)
        val sink = eventSink
        if (sink != null) {
            mainHandler.post {
                sink.success(mapOf("eventType" to "navigate", "tab" to tab))
            }
        } else {
            pendingOpenTab = tab
        }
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

    private fun handleSendPeerAction(call: MethodCall, result: MethodChannel.Result) {
        val targetToken = call.argument<String>("targetEphemeralId")
            ?.trim()
            ?.lowercase(Locale.US)
            .orEmpty()
        val type = call.argument<String>("type")?.trim().orEmpty()
        if (!HEX_TOKEN_REGEX.matches(targetToken) || type !in ALLOWED_ACTION_TYPES) {
            result.success("invalid_args")
            return
        }
        if (state != STATE_ACTIVE) {
            result.success("discovery_paused")
            return
        }
        val device = deviceByToken[targetToken]
        if (device == null || !hasRequiredPermissions()) {
            result.success("peer_not_live")
            return
        }
        val obj = JSONObject().apply {
            put("t", type)
            put("id", localEphemeralId)
            val name = call.argument<String>("displayName")?.trim().orEmpty().take(48)
            if (name.isNotEmpty()) put("n", name)
            val headline = call.argument<String>("headline")?.trim().orEmpty().take(80)
            if (headline.isNotEmpty()) put("h", headline)
            val handle = call.argument<String>("handle")?.trim().orEmpty().take(32)
            if (handle.isNotEmpty()) put("u", handle)
            val bodyArg = call.argument<String>("body")?.trim().orEmpty()
            val msgBody = if (type == "msg" && bodyArg.isEmpty()) headline else bodyArg
            if (msgBody.isNotEmpty()) {
                put("b", msgBody)
            }
        }
        val bytes = obj.toString().toByteArray(StandardCharsets.UTF_8)
        if (bytes.size > MAX_ACTION_BYTES) {
            result.success("payload_too_large")
            return
        }
        val replied = AtomicBoolean(false)
        val reply: (String) -> Unit = { outcome ->
            if (replied.compareAndSet(false, true)) {
                mainHandler.post { result.success(outcome) }
            }
        }
        mainHandler.post {
            actionQueue.addLast(PendingActionWrite(device, bytes, onDone = reply))
            processNextWork()
        }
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
        localEphemeralId = token
        localPreviewBytes = previewBytes
        if (previewBytes.isEmpty()) {
            localAvatarGen.incrementAndGet()
            localAvatarBytes = ByteArray(0)
            syncPortrait = ByteArray(0)
        }

        startGattServer(manager)
        ensureNotificationChannel()
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU &&
            ContextCompat.checkSelfPermission(
                activity,
                Manifest.permission.POST_NOTIFICATIONS,
            ) != PackageManager.PERMISSION_GRANTED
        ) {
            ActivityCompat.requestPermissions(
                activity,
                arrayOf(Manifest.permission.POST_NOTIFICATIONS),
                REQUEST_NOTIF_PERMISSION,
            )
        }

        val leAdvertiser = adapter.bluetoothLeAdvertiser
        if (leAdvertiser != null) {
            startAdvertisingToken(leAdvertiser, token)
        }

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
        try {
            leScanner.startScan(listOf(uuidFilter, dataFilter), scanSettings, scanCallback)
        } catch (e: SecurityException) {
            Log.w(TAG, "BLE scan denied: ${e.message}")
            stopBleOperations()
            state = STATE_PERMISSION_DENIED
            result.success(mapOf("state" to state))
            return
        } catch (e: IllegalStateException) {
            Log.w(TAG, "BLE scan failed to start: ${e.message}")
            stopBleOperations()
            state = STATE_BLUETOOTH_OFF
            result.success(mapOf("state" to state))
            return
        }

        state = STATE_ACTIVE
        scheduleTokenRotation()
        result.success(mapOf("state" to state))
    }

    @SuppressLint("MissingPermission")
    private fun startAdvertisingToken(
        leAdvertiser: BluetoothLeAdvertiser,
        token: String,
    ) {
        val advertiseSettings = AdvertiseSettings.Builder()
            .setAdvertiseMode(AdvertiseSettings.ADVERTISE_MODE_BALANCED)
            .setTxPowerLevel(AdvertiseSettings.ADVERTISE_TX_POWER_MEDIUM)
            .setConnectable(true)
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
        try {
            leAdvertiser.startAdvertising(
                advertiseSettings,
                advertiseData,
                scanResponseData,
                advertiseCallback,
            )
        } catch (e: SecurityException) {
            Log.w(TAG, "BLE advertise denied: ${e.message}")
            activeAdvertiseCallback = null
            advertiser = null
        } catch (e: IllegalStateException) {
            Log.w(TAG, "BLE advertise failed to start: ${e.message}")
            activeAdvertiseCallback = null
            advertiser = null
        }
    }

    private fun scheduleTokenRotation() {
        // Re-arm the rotation timer without cancelling the pending radio restart.
        rotationRunnable?.let { mainHandler.removeCallbacks(it) }
        val runnable = Runnable {
            rotateLocalEphemeralId()
        }
        rotationRunnable = runnable
        mainHandler.postDelayed(runnable, ROTATION_INTERVAL_MS)
    }

    private fun cancelTokenRotation() {
        rotationRunnable?.let { mainHandler.removeCallbacks(it) }
        rotationRunnable = null
        restartAdvertiseRunnable?.let { mainHandler.removeCallbacks(it) }
        restartAdvertiseRunnable = null
    }

    @SuppressLint("MissingPermission")
    private fun rotateLocalEphemeralId() {
        if (state != STATE_ACTIVE || !hasRequiredPermissions()) {
            cancelTokenRotation()
            return
        }
        val adapter = getBluetoothAdapter()
        if (adapter == null || !adapter.isEnabled) {
            cancelTokenRotation()
            return
        }
        val newToken = generateEphemeralToken()
        localEphemeralId = newToken
        try {
            activeAdvertiseCallback?.let { advertiser?.stopAdvertising(it) }
        } catch (_: SecurityException) {
        } catch (_: IllegalStateException) {
        } finally {
            activeAdvertiseCallback = null
            advertiser = null
        }
        restartAdvertiseRunnable?.let { mainHandler.removeCallbacks(it) }
        val restartRunnable = Runnable {
            restartAdvertiseRunnable = null
            if (state != STATE_ACTIVE || !hasRequiredPermissions()) return@Runnable
            val currentAdapter = getBluetoothAdapter()
            if (currentAdapter == null || !currentAdapter.isEnabled) return@Runnable
            val leAdvertiser = currentAdapter.bluetoothLeAdvertiser ?: return@Runnable
            startAdvertisingToken(leAdvertiser, localEphemeralId)
        }
        restartAdvertiseRunnable = restartRunnable
        mainHandler.postDelayed(restartRunnable, 200L)
        Log.i(TAG, "Rotated local BLE ephemeral ID")
        scheduleTokenRotation()
    }

    private fun generateEphemeralToken(): String {
        val bytes = ByteArray(TOKEN_BYTE_LENGTH)
        secureRandom.nextBytes(bytes)
        return encodeHexToken(bytes)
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
                    val data = when (characteristic.uuid) {
                        PREVIEW_CHAR_UUID -> localPreviewBytes
                        AVATAR_CHAR_UUID -> if (localPreviewBytes.isEmpty()) ByteArray(0) else localAvatarBytes
                        else -> {
                            gattServer?.sendResponse(
                                device,
                                requestId,
                                BluetoothGatt.GATT_FAILURE,
                                offset,
                                null,
                            )
                            return
                        }
                    }
                    if (offset < 0 || offset > data.size) {
                        gattServer?.sendResponse(
                            device,
                            requestId,
                            BluetoothGatt.GATT_INVALID_OFFSET,
                            offset,
                            null,
                        )
                        return
                    }
                    val slice = if (offset == data.size) {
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

                override fun onCharacteristicWriteRequest(
                    device: BluetoothDevice,
                    requestId: Int,
                    characteristic: BluetoothGattCharacteristic,
                    preparedWrite: Boolean,
                    responseNeeded: Boolean,
                    offset: Int,
                    value: ByteArray?,
                ) {
                    if (characteristic.uuid != ACTION_CHAR_UUID ||
                        value == null ||
                        value.isEmpty() ||
                        value.size > MAX_ACTION_BYTES ||
                        offset < 0 ||
                        offset > MAX_ACTION_BYTES ||
                        preparedWrite
                    ) {
                        if (responseNeeded) {
                            gattServer?.sendResponse(
                                device,
                                requestId,
                                BluetoothGatt.GATT_FAILURE,
                                offset,
                                null,
                            )
                        }
                        return
                    }
                    val parsed = parseIncomingAction(device, value)
                    if (responseNeeded) {
                        gattServer?.sendResponse(
                            device,
                            requestId,
                            if (parsed) BluetoothGatt.GATT_SUCCESS else BluetoothGatt.GATT_FAILURE,
                            offset,
                            value,
                        )
                    }
                }
            }) ?: return

            val service = BluetoothGattService(
                SERVICE_UUID,
                BluetoothGattService.SERVICE_TYPE_PRIMARY,
            )
            service.addCharacteristic(
                BluetoothGattCharacteristic(
                    PREVIEW_CHAR_UUID,
                    BluetoothGattCharacteristic.PROPERTY_READ,
                    BluetoothGattCharacteristic.PERMISSION_READ,
                ),
            )
            service.addCharacteristic(
                BluetoothGattCharacteristic(
                    AVATAR_CHAR_UUID,
                    BluetoothGattCharacteristic.PROPERTY_READ,
                    BluetoothGattCharacteristic.PERMISSION_READ,
                ),
            )
            service.addCharacteristic(
                BluetoothGattCharacteristic(
                    ACTION_CHAR_UUID,
                    BluetoothGattCharacteristic.PROPERTY_WRITE,
                    BluetoothGattCharacteristic.PERMISSION_WRITE,
                ),
            )
            server.addService(service)
            gattServer = server
        } catch (e: SecurityException) {
            Log.w(TAG, "Unable to open GATT server: ${e.message}")
        }
    }

    private fun parseIncomingAction(device: BluetoothDevice, bytes: ByteArray): Boolean {
        return try {
            val obj = JSONObject(String(bytes, StandardCharsets.UTF_8))
            val type = obj.optString("t", "").trim()
            val senderId = obj.optString("id", "").trim().lowercase(Locale.US)
            if (type !in ALLOWED_ACTION_TYPES || !HEX_TOKEN_REGEX.matches(senderId)) {
                return false
            }
            val name = obj.optString("n", "").trim().take(48)
            val normalizedName = name.lowercase(Locale.US)
            if (normalizedName.isNotEmpty() && normalizedName in blockedNames) {
                return false
            }
            val headline = obj.optString("h", "").trim().take(80)
            val handle = obj.optString("u", "").trim().take(32)
            val rawBody = obj.optString("b", "").trim()
            val body = if (type == "msg" && rawBody.isEmpty()) headline else rawBody
            deviceByToken[senderId] = device
            val avatarPath = existingPeerAvatarPath(senderId).orEmpty()
            val payload = mutableMapOf(
                "eventType" to "action",
                "type" to type,
                "senderEphemeralId" to senderId,
                "displayName" to name,
                "headline" to headline,
                "handle" to handle,
                "avatarPath" to avatarPath,
            )
            if (body.isNotEmpty()) {
                payload["body"] = body
            }
            if (type == "msg" && headline.startsWith("nx1:")) {
                // Fragments contain base64. Do not show their transport data.
                val fields = headline.split(':')
                val count = fields.getOrNull(3)?.toIntOrNull() ?: return false
                val index = fields.getOrNull(2)?.toIntOrNull() ?: return false
                if (fields.size != 4 || count !in 2..42 || index !in 0 until count) return false
                if (index == count - 1) postSystemNotification(type, name, "")
            } else {
                postSystemNotification(type, name, if (type == "msg") body else headline)
            }
            mainHandler.post { eventSink?.success(payload) }
            true
        } catch (_: Exception) {
            false
        }
    }

    private fun ensureNotificationChannel() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val nm = activity.getSystemService(Context.NOTIFICATION_SERVICE)
                as? NotificationManager ?: return
            if (nm.getNotificationChannel(NOTIF_CHANNEL_ID) == null) {
                val channel = NotificationChannel(
                    NOTIF_CHANNEL_ID,
                    "Nearby Connections",
                    NotificationManager.IMPORTANCE_HIGH,
                ).apply {
                    description = "Alerts for nearby connection requests and replies."
                    enableVibration(true)
                }
                nm.createNotificationChannel(channel)
            }
        }
    }

    private fun postSystemNotification(type: String, name: String, headline: String) {
        val normalizedName = name.trim().lowercase(Locale.US)
        if (normalizedName.isNotEmpty() && normalizedName in blockedNames) {
            return
        }
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU &&
            ContextCompat.checkSelfPermission(
                activity,
                Manifest.permission.POST_NOTIFICATIONS,
            ) != PackageManager.PERMISSION_GRANTED
        ) {
            return
        }
        try {
            ensureNotificationChannel()
            val nm = activity.getSystemService(Context.NOTIFICATION_SERVICE)
                as? NotificationManager ?: return
            val safeName = name.ifEmpty { "Someone nearby" }
            val (title, body, openTab) = when (type) {
                "req" -> Triple(
                    "$safeName wants to connect",
                    headline.ifEmpty { "Tap to accept or decline in Network." },
                    "requests",
                )
                "acc" -> Triple(
                    "$safeName accepted your request",
                    "You are now connected in NEXORA.",
                    "connections",
                )
                "dec" -> Triple(
                    "$safeName declined your request",
                    "Connection request was declined.",
                    "connections",
                )
                "msg" -> Triple(
                    "$safeName sent a message",
                    headline.ifEmpty { "Open Messages to read." },
                    "messages",
                )
                else -> return
            }
            val launchIntent = activity.packageManager
                .getLaunchIntentForPackage(activity.packageName)
                ?.apply {
                    flags = Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_CLEAR_TOP
                    putExtra(EXTRA_OPEN_TAB, openTab)
                }
            val pendingFlags = PendingIntent.FLAG_UPDATE_CURRENT or
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                    PendingIntent.FLAG_IMMUTABLE
                } else {
                    0
                }
            val notifId = notifIdCounter.getAndIncrement()
            val contentIntent = launchIntent?.let {
                PendingIntent.getActivity(activity, notifId, it, pendingFlags)
            }
            val builder = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                Notification.Builder(activity, NOTIF_CHANNEL_ID)
            } else {
                @Suppress("DEPRECATION")
                Notification.Builder(activity)
            }
            builder
                .setSmallIcon(activity.applicationInfo.icon)
                .setContentTitle(title)
                .setContentText(body)
                .setAutoCancel(true)
            if (contentIntent != null) {
                builder.setContentIntent(contentIntent)
            }
            nm.notify(notifId, builder.build())
        } catch (e: Exception) {
            Log.w(TAG, "Unable to show notification: ${e.message}")
        }
    }

    private fun handleScanResult(scanResult: ScanResult) {
        val bytes = scanResult.scanRecord?.getServiceData(SERVICE_PARCEL_UUID) ?: return
        if (bytes.size != TOKEN_BYTE_LENGTH) return

        val ephemeralId = encodeHexToken(bytes)
        val device = scanResult.device ?: return
        deviceByToken[ephemeralId] = device

        mainHandler.post {
            eventSink?.success(
                mapOf(
                    "eventType" to "signal",
                    "ephemeralId" to ephemeralId,
                    "seenAtIso" to utcNowIso(),
                    "approxBand" to "nearby",
                ),
            )
        }

        val now = System.currentTimeMillis()
        val lastOk = lastSuccessMs[ephemeralId] ?: 0L
        if (now - lastOk < FETCH_SUCCESS_COOLDOWN_MS) return
        val lastTry = lastAttemptMs[ephemeralId] ?: 0L
        if (now - lastTry < FETCH_RETRY_COOLDOWN_MS) return
        lastAttemptMs[ephemeralId] = now

        mainHandler.post {
            if (state != STATE_ACTIVE) return@post
            if (fetchQueue.any { it.second == ephemeralId }) return@post
            fetchQueue.addLast(Pair(device, ephemeralId))
            processNextWork()
        }
    }

    private fun processNextWork() {
        if (isFetching || state != STATE_ACTIVE || !hasRequiredPermissions()) {
            while (actionQueue.isNotEmpty() && state != STATE_ACTIVE) {
                actionQueue.pollFirst()?.onDone?.invoke("peer_not_live")
            }
            return
        }
        val pendingAction = actionQueue.pollFirst()
        if (pendingAction != null) {
            performActionWrite(pendingAction)
            return
        }
        val nextFetch = fetchQueue.pollFirst() ?: return
        performProfileFetch(nextFetch.first, nextFetch.second)
    }

    @SuppressLint("MissingPermission")
    private fun performActionWrite(item: PendingActionWrite) {
        isFetching = true
        activeAction = item
        val done = AtomicBoolean(false)
        fun finish(gatt: BluetoothGatt?, outcome: String) {
            if (!done.compareAndSet(false, true)) return
            mainHandler.post {
                if (activeAction === item) activeAction = null
            }
            if (gatt != null && activeClientGatt !== gatt) return
            if (outcome == "gatt_error" && !item.retried && state == STATE_ACTIVE) {
                val retriedItem = item.copy(retried = true)
                lateinit var retryEntry: Pair<Runnable, PendingActionWrite>
                val retryRunnable = Runnable {
                    synchronized(pendingRetryActions) {
                        pendingRetryActions.remove(retryEntry)
                    }
                    if (state != STATE_ACTIVE) {
                        retriedItem.onDone("peer_not_live")
                        return@Runnable
                    }
                    actionQueue.addFirst(retriedItem)
                    processNextWork()
                }
                retryEntry = Pair(retryRunnable, retriedItem)
                synchronized(pendingRetryActions) {
                    pendingRetryActions.add(retryEntry)
                }
                mainHandler.postDelayed(retryRunnable, 400)
            } else {
                item.onDone(outcome)
            }
            if (gatt != null) {
                finishGattWork(gatt)
            } else {
                mainHandler.post {
                    isFetching = false
                    processNextWork()
                }
            }
        }

        try {
            val discovered = AtomicBoolean(false)
            val callback = object : BluetoothGattCallback() {
                override fun onConnectionStateChange(
                    gatt: BluetoothGatt,
                    status: Int,
                    newState: Int,
                ) {
                    if (newState == BluetoothProfile.STATE_CONNECTED &&
                        status == BluetoothGatt.GATT_SUCCESS
                    ) {
                        if (!gatt.requestMtu(512) && discovered.compareAndSet(false, true)) {
                            gatt.discoverServices()
                        } else {
                            mainHandler.postDelayed({
                                if (state != STATE_ACTIVE ||
                                    activeClientGatt !== gatt ||
                                    !hasRequiredPermissions()
                                ) {
                                    return@postDelayed
                                }
                                if (discovered.compareAndSet(false, true)) {
                                    try {
                                        gatt.discoverServices()
                                    } catch (_: SecurityException) {
                                        finish(gatt, "permission_denied")
                                    }
                                }
                            }, MTU_FALLBACK_MS)
                        }
                    } else if (status == 133 || status != BluetoothGatt.GATT_SUCCESS) {
                        finish(gatt, "gatt_error")
                    } else if (newState == BluetoothProfile.STATE_DISCONNECTED) {
                        finish(gatt, "gatt_disconnected")
                    }
                }

                override fun onMtuChanged(gatt: BluetoothGatt, mtu: Int, status: Int) {
                    if (discovered.compareAndSet(false, true)) {
                        mainHandler.postDelayed({
                            if (state != STATE_ACTIVE ||
                                activeClientGatt !== gatt ||
                                !hasRequiredPermissions()
                            ) {
                                return@postDelayed
                            }
                            try {
                                gatt.discoverServices()
                            } catch (_: SecurityException) {
                                finish(gatt, "permission_denied")
                            }
                        }, 80)
                    }
                }

                override fun onServicesDiscovered(gatt: BluetoothGatt, status: Int) {
                    if (status != BluetoothGatt.GATT_SUCCESS) {
                        finish(gatt, "gatt_error")
                        return
                    }
                    val char = gatt.getService(SERVICE_UUID)
                        ?.getCharacteristic(ACTION_CHAR_UUID)
                    if (char == null) {
                        finish(gatt, "peer_outdated")
                        return
                    }
                    val ok = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                        gatt.writeCharacteristic(
                            char,
                            item.payloadBytes,
                            BluetoothGattCharacteristic.WRITE_TYPE_DEFAULT,
                        ) == BluetoothGatt.GATT_SUCCESS
                    } else {
                        @Suppress("DEPRECATION")
                        char.value = item.payloadBytes
                        char.writeType = BluetoothGattCharacteristic.WRITE_TYPE_DEFAULT
                        @Suppress("DEPRECATION")
                        gatt.writeCharacteristic(char)
                    }
                    if (!ok) finish(gatt, "gatt_error")
                }

                override fun onCharacteristicWrite(
                    gatt: BluetoothGatt,
                    characteristic: BluetoothGattCharacteristic,
                    status: Int,
                ) {
                    finish(
                        gatt,
                        if (status == BluetoothGatt.GATT_SUCCESS) "delivered" else "gatt_error",
                    )
                }
            }

            val gatt = connectGattLe(item.device, callback)
            if (gatt == null) {
                finish(null, "gatt_error")
                return
            }
            activeClientGatt = gatt
            scheduleTimeout(gatt) { finish(gatt, "timeout") }
        } catch (e: SecurityException) {
            Log.w(TAG, "GATT action write skipped: ${e.message}")
            finish(null, "permission_denied")
        }
    }

    @SuppressLint("MissingPermission")
    private fun performProfileFetch(device: BluetoothDevice, ephemeralId: String) {
        isFetching = true
        var readingAvatar = false
        var previewBytesRead: ByteArray? = null
        var avatarRetried = false
        val discovered = AtomicBoolean(false)

        try {
            val callback = object : BluetoothGattCallback() {
                override fun onConnectionStateChange(
                    gatt: BluetoothGatt,
                    status: Int,
                    newState: Int,
                ) {
                    if (newState == BluetoothProfile.STATE_CONNECTED &&
                        status == BluetoothGatt.GATT_SUCCESS
                    ) {
                        if (!gatt.requestMtu(512) && discovered.compareAndSet(false, true)) {
                            gatt.discoverServices()
                        } else {
                            mainHandler.postDelayed({
                                if (state != STATE_ACTIVE ||
                                    activeClientGatt !== gatt ||
                                    !hasRequiredPermissions()
                                ) {
                                    return@postDelayed
                                }
                                if (discovered.compareAndSet(false, true)) {
                                    try {
                                        gatt.discoverServices()
                                    } catch (_: SecurityException) {
                                        finishGattWork(gatt)
                                    }
                                }
                            }, MTU_FALLBACK_MS)
                        }
                    } else if (newState == BluetoothProfile.STATE_DISCONNECTED ||
                        status != BluetoothGatt.GATT_SUCCESS
                    ) {
                        finishGattWork(gatt)
                    }
                }

                override fun onMtuChanged(gatt: BluetoothGatt, mtu: Int, status: Int) {
                    if (discovered.compareAndSet(false, true)) {
                        mainHandler.postDelayed({
                            if (state != STATE_ACTIVE ||
                                activeClientGatt !== gatt ||
                                !hasRequiredPermissions()
                            ) {
                                return@postDelayed
                            }
                            try {
                                gatt.discoverServices()
                            } catch (_: SecurityException) {
                                finishGattWork(gatt)
                            }
                        }, 80)
                    }
                }

                override fun onServicesDiscovered(gatt: BluetoothGatt, status: Int) {
                    if (status != BluetoothGatt.GATT_SUCCESS) {
                        finishGattWork(gatt)
                        return
                    }
                    val char = gatt.getService(SERVICE_UUID)
                        ?.getCharacteristic(PREVIEW_CHAR_UUID)
                    if (char == null || !gatt.readCharacteristic(char)) {
                        finishGattWork(gatt)
                    }
                }

                private fun handleRead(gatt: BluetoothGatt, uuid: UUID, value: ByteArray?) {
                    if (activeClientGatt !== gatt) return
                    if (uuid == PREVIEW_CHAR_UUID) {
                        previewBytesRead = value
                        if (value != null && value.isNotEmpty()) {
                            emitPreviewFromBytes(ephemeralId, value, null)
                        }
                        val avatarChar = gatt.getService(SERVICE_UUID)
                            ?.getCharacteristic(AVATAR_CHAR_UUID)
                        if (avatarChar != null) {
                            readingAvatar = true
                            mainHandler.postDelayed({
                                if (state != STATE_ACTIVE ||
                                    activeClientGatt !== gatt ||
                                    !hasRequiredPermissions()
                                ) {
                                    return@postDelayed
                                }
                                try {
                                    if (!gatt.readCharacteristic(avatarChar)) {
                                        finishGattWork(gatt)
                                    }
                                } catch (_: SecurityException) {
                                    finishGattWork(gatt)
                                }
                            }, 60)
                            return
                        }
                        if (value != null && value.isNotEmpty()) {
                            lastSuccessMs[ephemeralId] = System.currentTimeMillis()
                        }
                        finishGattWork(gatt)
                    } else if (uuid == AVATAR_CHAR_UUID && readingAvatar) {
                        val savedPath = if (value == null || value.isEmpty()) null else savePeerAvatar(ephemeralId, value)
                        if (savedPath == null && !avatarRetried && previewBytesRead?.isNotEmpty() == true) {
                            // Compression may still be finishing. Retry once even
                            // if the scanner emits no further advertisements.
                            avatarRetried = true
                            mainHandler.postDelayed({
                                if (activeClientGatt !== gatt) return@postDelayed
                                val retry = gatt.getService(SERVICE_UUID)?.getCharacteristic(AVATAR_CHAR_UUID)
                                try {
                                    if (retry == null || !hasRequiredPermissions() || !gatt.readCharacteristic(retry)) {
                                        finishGattWork(gatt)
                                    }
                                } catch (_: SecurityException) {
                                    finishGattWork(gatt)
                                }
                            }, 450L)
                            return
                        }
                        if (savedPath != null && previewBytesRead != null) {
                            emitPreviewFromBytes(ephemeralId, previewBytesRead, savedPath)
                        }
                        // An empty first read can race the sender's thumbnail compression.
                        if (savedPath != null) {
                            lastSuccessMs[ephemeralId] = System.currentTimeMillis()
                        }
                        finishGattWork(gatt)
                    } else {
                        finishGattWork(gatt)
                    }
                }

                @Deprecated("Deprecated in Java")
                override fun onCharacteristicRead(
                    gatt: BluetoothGatt,
                    characteristic: BluetoothGattCharacteristic,
                    status: Int,
                ) {
                    if (status == BluetoothGatt.GATT_SUCCESS) {
                        handleRead(gatt, characteristic.uuid, characteristic.value)
                    } else {
                        finishGattWork(gatt)
                    }
                }

                override fun onCharacteristicRead(
                    gatt: BluetoothGatt,
                    characteristic: BluetoothGattCharacteristic,
                    value: ByteArray,
                    status: Int,
                ) {
                    if (status == BluetoothGatt.GATT_SUCCESS) {
                        handleRead(gatt, characteristic.uuid, value)
                    } else {
                        finishGattWork(gatt)
                    }
                }
            }

            val gatt = connectGattLe(device, callback) ?: run {
                isFetching = false
                processNextWork()
                return
            }
            activeClientGatt = gatt
            scheduleTimeout(gatt) { finishGattWork(gatt) }
        } catch (e: SecurityException) {
            isFetching = false
            Log.w(TAG, "GATT read skipped: ${e.message}")
            processNextWork()
        }
    }

    @SuppressLint("MissingPermission")
    private fun connectGattLe(
        device: BluetoothDevice,
        callback: BluetoothGattCallback,
    ): BluetoothGatt? {
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            device.connectGatt(
                activity,
                false,
                callback,
                BluetoothDevice.TRANSPORT_LE,
            )
        } else {
            device.connectGatt(activity, false, callback)
        }
    }

    private fun scheduleTimeout(gatt: BluetoothGatt, onTimeout: () -> Unit) {
        activeTimeoutRunnable?.let { mainHandler.removeCallbacks(it) }
        val runnable = Runnable {
            if (isFetching && activeClientGatt === gatt) {
                onTimeout()
            }
        }
        activeTimeoutRunnable = runnable
        mainHandler.postDelayed(runnable, GATT_TIMEOUT_MS)
    }

    @SuppressLint("MissingPermission")
    private fun finishGattWork(gatt: BluetoothGatt) {
        mainHandler.post {
            // The disconnect callback from an earlier read can arrive after
            // another read or message write owns the radio.
            if (activeClientGatt !== gatt) return@post
            activeTimeoutRunnable?.let { mainHandler.removeCallbacks(it) }
            activeTimeoutRunnable = null
            activeClientGatt = null
            try {
                gatt.disconnect()
                gatt.close()
            } catch (_: Exception) {
            }
            isFetching = false
            processNextWork()
        }
    }

    private fun emitPreviewFromBytes(
        ephemeralId: String,
        bytes: ByteArray?,
        avatarPath: String?,
    ) {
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

            val payload = mutableMapOf<String, Any>(
                "eventType" to "signal",
                "ephemeralId" to ephemeralId,
                "seenAtIso" to utcNowIso(),
                "approxBand" to "nearby",
                "displayName" to name,
                "headline" to headline,
                "bio" to bio,
                "roleLabel" to roleLabel,
                "statusLabel" to statusLabel,
                "availabilityTag" to availabilityTag,
                "openUntil" to obj.optLong("x", 0L),
                "openFor" to obj.optString("o", "").trim().take(30),
                "handle" to handle,
                "skills" to skills,
                "interests" to interests,
            )
            val resolvedAvatar = avatarPath ?: existingPeerAvatarPath(ephemeralId)
            if (!resolvedAvatar.isNullOrEmpty()) {
                payload["avatarPath"] = resolvedAvatar
            }
            mainHandler.post { eventSink?.success(payload) }
        } catch (_: Exception) {
            // Ignore malformed peer payloads safely.
        }
    }

    @Suppress("DEPRECATION")
    private fun compressAvatarThumbnail(rawPath: String?, portrait: ByteArrayOutputStream): ByteArray {
        val cleaned = rawPath?.trim().orEmpty().removePrefix("file://")
        if (cleaned.isEmpty() || cleaned.startsWith("https://")) return ByteArray(0)
        return try {
            val file = File(cleaned)
            if (!file.exists() || !file.isFile) return ByteArray(0)
            val bounds = BitmapFactory.Options().apply { inJustDecodeBounds = true }
            BitmapFactory.decodeFile(file.absolutePath, bounds)
            var sample = 1
            if (bounds.outWidth > 0 && bounds.outHeight > 0) {
                while (bounds.outWidth / sample > 128 || bounds.outHeight / sample > 128) {
                    sample *= 2
                }
            }
            val rawDecoded = BitmapFactory.decodeFile(
                file.absolutePath,
                BitmapFactory.Options().apply { inSampleSize = sample },
            ) ?: return ByteArray(0)
            val decoded = applyExifOrientation(file.absolutePath, rawDecoded)
            val square = centerCropSquare(decoded)

            if (!square.compress(Bitmap.CompressFormat.JPEG, 88, portrait) ||
                portrait.size() > 180 * 1024) portrait.reset()
            val format = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
                Bitmap.CompressFormat.WEBP_LOSSY
            } else {
                Bitmap.CompressFormat.WEBP
            }
            val out = ByteArrayOutputStream()
            // Center-crop square first, then ladder down size & quality so the
            // thumbnail always fits in ONE single BLE GATT read (<= 508 bytes,
            // never truncated by Android's single-call readCharacteristic limit).
            for (px in listOf(48, 40, 32, 28, 24, 20)) {
                val scaled = Bitmap.createScaledBitmap(square, px, px, true)
                for (quality in listOf(55, 40, 28, 18, 10, 5, 1)) {
                    out.reset()
                    scaled.compress(format, quality, out)
                    if (out.size() in 24..MAX_AVATAR_BYTES) {
                        if (scaled !== square) scaled.recycle()
                        if (square !== decoded) square.recycle()
                        decoded.recycle()
                        return out.toByteArray()
                    }
                }
                if (scaled !== square) scaled.recycle()
            }
            // Fallback: compact JPEG thumbnail if WebP exceeded MAX_AVATAR_BYTES
            for (px in listOf(24, 20, 16)) {
                val scaled = Bitmap.createScaledBitmap(square, px, px, true)
                for (quality in listOf(30, 18, 10)) {
                    out.reset()
                    scaled.compress(Bitmap.CompressFormat.JPEG, quality, out)
                    if (out.size() in 24..MAX_AVATAR_BYTES) {
                        if (scaled !== square) scaled.recycle()
                        if (square !== decoded) square.recycle()
                        decoded.recycle()
                        return out.toByteArray()
                    }
                }
                if (scaled !== square) scaled.recycle()
            }
            if (square !== decoded) square.recycle()
            decoded.recycle()
            ByteArray(0)
        } catch (_: Throwable) {
            ByteArray(0)
        }
    }

    private fun centerCropSquare(bitmap: Bitmap): Bitmap {
        val size = minOf(bitmap.width, bitmap.height)
        if (size <= 0 || bitmap.width == bitmap.height) return bitmap
        val x = (bitmap.width - size) / 2
        val y = (bitmap.height - size) / 2
        return try {
            Bitmap.createBitmap(bitmap, x, y, size, size)
        } catch (_: Throwable) {
            bitmap
        }
    }

    private fun applyExifOrientation(path: String, bitmap: Bitmap): Bitmap {
        return try {
            val exif = ExifInterface(path)
            val orientation = exif.getAttributeInt(
                ExifInterface.TAG_ORIENTATION,
                ExifInterface.ORIENTATION_NORMAL,
            )
            val degrees = when (orientation) {
                ExifInterface.ORIENTATION_ROTATE_90 -> 90f
                ExifInterface.ORIENTATION_ROTATE_180 -> 180f
                ExifInterface.ORIENTATION_ROTATE_270 -> 270f
                else -> return bitmap
            }
            val matrix = Matrix().apply { postRotate(degrees) }
            val rotated = Bitmap.createBitmap(
                bitmap, 0, 0, bitmap.width, bitmap.height, matrix, true,
            )
            if (rotated !== bitmap) bitmap.recycle()
            rotated
        } catch (_: Throwable) {
            bitmap
        }
    }

    private fun peerAvatarDir(): File {
        val dir = File(activity.filesDir, "peer_avatars")
        if (!dir.exists()) dir.mkdirs()
        return dir
    }

    private fun clearPeerAvatarsDir() {
        try {
            val dir = File(activity.filesDir, "peer_avatars")
            if (dir.exists()) {
                dir.listFiles()?.forEach { file ->
                    try {
                        file.delete()
                    } catch (_: Exception) {
                    }
                }
            }
        } catch (_: Exception) {
        }
    }

    private fun existingPeerAvatarPath(ephemeralId: String): String? {
        if (!HEX_TOKEN_REGEX.matches(ephemeralId)) return null
        val dir = peerAvatarDir()
        val latest = dir.listFiles { f ->
            f.name.startsWith("$ephemeralId-") && (f.extension == "webp" || f.extension == "jpg")
        }?.maxByOrNull { it.lastModified() }
        if (latest != null) return latest.absolutePath
        val webp = File(dir, "$ephemeralId.webp")
        if (webp.exists()) return webp.absolutePath
        val jpg = File(dir, "$ephemeralId.jpg")
        if (jpg.exists()) return jpg.absolutePath
        return null
    }

    private fun isWebp(bytes: ByteArray): Boolean {
        if (bytes.size < 12) return false
        return bytes[0] == 'R'.code.toByte() &&
            bytes[1] == 'I'.code.toByte() &&
            bytes[2] == 'F'.code.toByte() &&
            bytes[3] == 'F'.code.toByte() &&
            bytes[8] == 'W'.code.toByte() &&
            bytes[9] == 'E'.code.toByte() &&
            bytes[10] == 'B'.code.toByte() &&
            bytes[11] == 'P'.code.toByte()
    }

    private fun isJpeg(bytes: ByteArray): Boolean {
        if (bytes.size < 4) return false
        val b0 = bytes[0].toInt() and 0xFF
        val b1 = bytes[1].toInt() and 0xFF
        return b0 == 0xFF && b1 == 0xD8
    }

    private fun savePeerAvatar(ephemeralId: String, bytes: ByteArray?): String? {
        if (bytes == null || bytes.size < 12 || bytes.size > MAX_AVATAR_BYTES) {
            Log.w(TAG, "Peer avatar rejected: size=${bytes?.size ?: -1}")
            return null
        }
        if (!HEX_TOKEN_REGEX.matches(ephemeralId)) return null
        val ext = when {
            isWebp(bytes) -> "webp"
            isJpeg(bytes) -> "jpg"
            else -> {
                Log.w(TAG, "Peer avatar rejected: unknown header (${bytes.size} bytes)")
                return null
            }
        }
        return try {
            val dir = peerAvatarDir()
            // Reject truncated reads before treating this scan as successful.
            if (ext == "webp") {
                val length = java.nio.ByteBuffer.wrap(bytes, 4, 4)
                    .order(java.nio.ByteOrder.LITTLE_ENDIAN).int
                if (length != bytes.size - 8) return null
            }
            val bounds = BitmapFactory.Options().apply { inJustDecodeBounds = true }
            BitmapFactory.decodeByteArray(bytes, 0, bytes.size, bounds)
            if (bounds.outWidth !in 1..128 || bounds.outHeight !in 1..128) return null
            BitmapFactory.decodeByteArray(bytes, 0, bytes.size)?.recycle() ?: return null
            // Flutter caches FileImage by path. A changed image must have a
            // new identity even when the advertising token stays the same.
            val version = java.util.zip.CRC32().apply { update(bytes) }.value
            val file = File(dir, "$ephemeralId-$version.$ext")
            if (file.isFile && file.length() == bytes.size.toLong()) return file.absolutePath
            val temp = File.createTempFile("avatar-", ".part", dir)
            try {
                temp.writeBytes(bytes)
                if (!temp.renameTo(file)) return null
            } finally {
                temp.delete()
            }
            dir.listFiles()?.filter {
                it != file && (it.name.startsWith("$ephemeralId-") ||
                    it.name == "$ephemeralId.webp" || it.name == "$ephemeralId.jpg")
            }?.forEach { it.delete() }
            file.absolutePath
        } catch (_: Exception) {
            null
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

        val deadline = (previewMap["openUntil"] as? Number)?.toLong() ?: 0L
        val topic = (previewMap["openFor"] as? String)?.trim().orEmpty().take(30)
        val fullBytes = buildPreviewBytes(deadline, topic,
            name, headline, bio, roleLabel, statusLabel,
            availabilityTag, handle, skillsJson, interestsJson,
        )
        if (fullBytes.size <= MAX_PREVIEW_BYTES) return fullBytes

        val candidates = listOf(
            buildPreviewBytes(deadline, topic,
                name, headline, bio.take(80), roleLabel, statusLabel,
                availabilityTag, handle, skillsJson, interestsJson,
            ),
            buildPreviewBytes(deadline, topic,
                name, headline, "", roleLabel, statusLabel,
                availabilityTag, handle, skillsJson, JSONArray(),
            ),
            buildPreviewBytes(deadline, topic,
                name, headline, "", roleLabel, statusLabel,
                "", "", encodeStringList(previewMap["skills"], 2, 24), JSONArray(),
            ),
            buildPreviewBytes(deadline, topic,
                name, headline, "", roleLabel, "", "", "", JSONArray(), JSONArray(),
            ),
            buildPreviewBytes(deadline, topic,
                name, "", "", roleLabel, "", "", "", JSONArray(), JSONArray(),
            ),
        )
        return candidates.firstOrNull { it.size <= MAX_PREVIEW_BYTES } ?: ByteArray(0)
    }

    private fun buildPreviewBytes(
        deadline: Long,
        topic: String,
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
            if (topic.isNotEmpty() && deadline > System.currentTimeMillis()) {
                put("x", deadline)
                put("o", topic)
            }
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
        cancelTokenRotation()
        activeAction?.onDone?.invoke("peer_not_live")
        activeAction = null
        fetchQueue.clear()
        val cancelledRetries = synchronized(pendingRetryActions) {
            val copy = pendingRetryActions.toList()
            pendingRetryActions.clear()
            copy
        }
        for ((runnable, retryItem) in cancelledRetries) {
            mainHandler.removeCallbacks(runnable)
            retryItem.onDone("peer_not_live")
        }
        while (actionQueue.isNotEmpty()) {
            actionQueue.pollFirst()?.onDone?.invoke("peer_not_live")
        }
        isFetching = false
        activeTimeoutRunnable?.let { mainHandler.removeCallbacks(it) }
        activeTimeoutRunnable = null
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
        const val REQUEST_NOTIF_PERMISSION = 4202
        const val EXTRA_OPEN_TAB = "openTab"
        private const val NOTIF_CHANNEL_ID = "nexora_connections"
        const val TOKEN_BYTE_LENGTH = 8
        const val TOKEN_HEX_LENGTH = 16
        const val MAX_PREVIEW_BYTES = 480
        const val MAX_AVATAR_BYTES = 508
        const val MAX_ACTION_BYTES = 480
        const val ROTATION_INTERVAL_MS = 15L * 60L * 1000L
        const val FETCH_SUCCESS_COOLDOWN_MS = 60_000L
        const val FETCH_RETRY_COOLDOWN_MS = 6_000L
        const val MTU_FALLBACK_MS = 1_800L
        const val GATT_TIMEOUT_MS = 7_500L
        private const val TAG = "NexoraBleBridge"
        private val HEX_TOKEN_REGEX = Regex("^[0-9a-f]{16}$")
        private val ALLOWED_ACTION_TYPES = setOf("req", "acc", "dec", "msg")

        private val SERVICE_UUID: UUID = UUID.fromString("7e3a0001-6e65-786f-7261-000000000001")
        private val PREVIEW_CHAR_UUID: UUID = UUID.fromString("7e3a0002-6e65-786f-7261-000000000001")
        private val AVATAR_CHAR_UUID: UUID = UUID.fromString("7e3a0003-6e65-786f-7261-000000000001")
        private val ACTION_CHAR_UUID: UUID = UUID.fromString("7e3a0004-6e65-786f-7261-000000000001")
        private val SERVICE_PARCEL_UUID: ParcelUuid = ParcelUuid(SERVICE_UUID)
    }
}
