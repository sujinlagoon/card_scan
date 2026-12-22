package com.example.card_scanner

import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine

class MainActivity : FlutterActivity() {
    private var paddleBridge: PaddleOcrBridge? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        paddleBridge?.close()
        paddleBridge = PaddleOcrBridge(
            applicationContext,
            flutterEngine.dartExecutor.binaryMessenger,
        )
    }

    override fun cleanUpFlutterEngine(flutterEngine: FlutterEngine) {
        paddleBridge?.close()
        paddleBridge = null
        super.cleanUpFlutterEngine(flutterEngine)
    }
}
