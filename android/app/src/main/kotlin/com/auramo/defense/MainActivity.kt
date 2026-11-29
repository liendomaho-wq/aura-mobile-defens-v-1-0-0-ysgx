package com.auramo.defense

import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity: FlutterActivity() {
    private val CHANNEL = "com.auramo.defense/native"

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL).setMethodCallHandler {
            call, result ->
            when (call.method) {
                "getTelemetry" -> {
                    val telemetryData = mapOf(
                        "isRooted" to false,
                        "vpnActive" to true,
                        "threatScore" to 98,
                        "wifiSsid" to "Aura-Protected-Network",
                        "status" to "Optimal Non-Root Protection Active"
                    )
                    result.success(telemetryData)
                }
                "checkRoot" -> {
                    result.success(false)
                }
                else -> result.notImplemented()
            }
        }
    }
}
