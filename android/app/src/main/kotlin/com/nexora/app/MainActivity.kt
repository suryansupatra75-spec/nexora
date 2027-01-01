package com.nexora.app

import android.content.Intent
import com.nexora.app.storage.OfflineVault
import com.nexora.app.media.OfflineExchange
import com.nexora.app.ble.BleBridge
import com.nexora.app.media.MediaPickerBridge
import com.nexora.app.media.ChatFiles
import com.nexora.app.storage.LocalStoreBridge
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine

class MainActivity : FlutterActivity() {
    private var offlineVault: OfflineVault? = null
    private var offlineExchange: OfflineExchange? = null
    private var bleBridge: BleBridge? = null
    private var localStoreBridge: LocalStoreBridge? = null
    private var mediaPickerBridge: MediaPickerBridge? = null
    private var chatFiles: ChatFiles? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val messenger = flutterEngine.dartExecutor.binaryMessenger
        offlineVault = OfflineVault(this, messenger)
        bleBridge = BleBridge(this, messenger)
        offlineExchange = OfflineExchange(this, messenger) { peer ->
            bleBridge?.syncToken(peer)
        }
        bleBridge?.handleLaunchIntent(intent)
        localStoreBridge = LocalStoreBridge(applicationContext, messenger)
        mediaPickerBridge = MediaPickerBridge(this, messenger)
        chatFiles = ChatFiles(this, messenger)
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        bleBridge?.handleLaunchIntent(intent)
    }

    @Deprecated("Deprecated in Java")
    override fun onActivityResult(
        requestCode: Int,
        resultCode: Int,
        data: Intent?,
    ) {
        if (chatFiles?.result(requestCode, resultCode, data) == true) return
        if (mediaPickerBridge?.onActivityResult(requestCode, resultCode, data) == true) {
            return
        }
        super.onActivityResult(requestCode, resultCode, data)
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray,
    ) {
        if (offlineExchange?.permissions(requestCode) == true) return
        if (bleBridge?.onRequestPermissionsResult(requestCode, grantResults) == true) {
            return
        }
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
    }

    override fun onDestroy() {
        offlineExchange?.dispose()
        offlineVault?.dispose()
        bleBridge?.dispose()
        bleBridge = null
        localStoreBridge?.dispose()
        localStoreBridge = null
        chatFiles?.dispose()
        chatFiles = null
        mediaPickerBridge?.dispose()
        mediaPickerBridge = null
        super.onDestroy()
    }
}
