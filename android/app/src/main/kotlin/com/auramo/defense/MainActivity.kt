package com.auramo.defense

import android.content.Intent
import android.net.VpnService
import androidx.annotation.NonNull
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel
import android.os.Handler
import android.os.Looper

class MainActivity: FlutterActivity() {
    private val METHOD_CHANNEL = "com.auramo.defense/vpn_control"
    private val EVENT_CHANNEL = "com.auramo.defense/network_stream"
    private val VPN_REQUEST_CODE = 0xAF

    private var eventSink: EventChannel.EventSink? = null
    private val handler = Handler(Looper.getMainLooper())
    private var telemetryRunnable: Runnable? = null

    override fun configureFlutterEngine(@NonNull flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, METHOD_CHANNEL).setMethodCallHandler {
            call, result ->
            when (call.method) {
                "startVpn" -> {
                    val intent = VpnService.prepare(this)
                    if (intent != null) {
                        startActivityForResult(intent, VPN_REQUEST_CODE)
                        result.success(false)
                    } else {
                        startVpnService()
                        result.success(true)
                    }
                }
                "stopVpn" -> {
                    val intent = Intent(this, AuraVpnService::class.java).apply {
                        action = "STOP"
                    }
                    startService(intent)
                    result.success(true)
                }
                "isVpnActive" -> {
                    result.success(AuraVpnService.instance != null)
                }
                "getTelemetryStats" -> {
                    val stats = mapOf(
                        "queries" to AuraVpnService.totalQueriesCount,
                        "blocked" to AuraVpnService.blockedDomainsCount
                    )
                    result.success(stats)
                }
                else -> result.notImplemented()
            }
        }

        EventChannel(flutterEngine.dartExecutor.binaryMessenger, EVENT_CHANNEL).setStreamHandler(
            object : EventChannel.StreamHandler {
                override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
                    eventSink = events
                    startTelemetryEmission()
                }

                override fun onCancel(arguments: Any?) {
                    eventSink = null
                    stopTelemetryEmission()
                }
            }
        )
    }

    private fun startVpnService() {
        val intent = Intent(this, AuraVpnService::class.java)
        startService(intent)
    }

    private fun startTelemetryEmission() {
        telemetryRunnable = object : Runnable {
            override fun run() {
                val data = mapOf(
                    "timestamp" to System.currentTimeMillis(),
                    "queries" to AuraVpnService.totalQueriesCount,
                    "blocked" to AuraVpnService.blockedDomainsCount,
                    "status" to if (AuraVpnService.instance != null) "ACTIVE" else "IDLE"
                )
                eventSink?.success(data)
                handler.postDelayed(this, 1000)
            }
        }
        handler.post(telemetryRunnable as Runnable)
    }

    private fun stopTelemetryEmission() {
        telemetryRunnable?.let { handler.removeCallbacks(it) }
    }

    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode == VPN_REQUEST_CODE && resultCode == RESULT_OK) {
            startVpnService()
        }
    }
}