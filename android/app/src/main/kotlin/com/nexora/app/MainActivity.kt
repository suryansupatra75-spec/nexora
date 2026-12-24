package com.nexora.app

import com.nexora.app.ble.BleBridge
import com.nexora.app.storage.LocalStoreBridge
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine

class MainActivity : FlutterActivity() {
    private var bleBridge: BleBridge? = null
    private var localStoreBridge: LocalStoreBridge? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val messenger = flutterEngine.dartExecutor.binaryMessenger
        bleBridge = BleBridge(this, messenger)
        localStoreBridge = LocalStoreBridge(applicationContext, messenger)
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray,
    ) {
        if (bleBridge?.onRequestPermissionsResult(requestCode, grantResults) == true) {
            return
        }
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
    }

    override fun onDestroy() {
        bleBridge?.dispose()
        bleBridge = null
        localStoreBridge?.dispose()
        localStoreBridge = null
        super.onDestroy()
    }
}
