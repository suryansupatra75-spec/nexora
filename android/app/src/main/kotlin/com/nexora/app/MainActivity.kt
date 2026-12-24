package com.nexora.app

import com.nexora.app.ble.BleBridge
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine

class MainActivity : FlutterActivity() {
    private var bleBridge: BleBridge? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        bleBridge = BleBridge(flutterEngine.dartExecutor.binaryMessenger)
    }

    override fun onDestroy() {
        bleBridge?.dispose()
        bleBridge = null
        super.onDestroy()
    }
}
