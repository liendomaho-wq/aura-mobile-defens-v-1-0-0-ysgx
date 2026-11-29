package com.auramo.defense

import android.content.Intent
import android.net.VpnService
import android.os.Bundle
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel

class MainActivity: FlutterActivity() {
    private val METHOD_CHANNEL = "com.auramo.defense/network_guard"
    private val EVENT_CHANNEL = "com.auramo.defense/network_events"
    private var eventSink: EventChannel.EventSink? = null
    private val VPN_REQUEST_CODE = 0x99

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, METHOD_CHANNEL).setMethodCallHandler { call, result ->
            when (call.method) {
                "startFirewall" -> {
                    val intent = VpnService.prepare(this)
                    if (intent != null) {
                        startActivityForResult(intent, VPN_REQUEST_CODE)
                        result.success(false)
                    } else {
                        startVpnService()
                        result.success(true)
                    }
                }
                "stopFirewall" -> {
                    val intent = Intent(this, AuraVpnService::class.java).apply {
                        action = AuraVpnService.ACTION_STOP
                    }
                    startService(intent)
                    result.success(true)
                }
                "getFirewallStatus" -> {
                    val status = mapOf(
                        "active" to AuraVpnService.isRunning,
                        "blockedCount" to AuraVpnService.blockedDomainsCount.get(),
                        "totalQueries" to AuraVpnService.totalQueriesCount.get()
                    )
                    result.success(status)
                }
                else -> result.notImplemented()
            }
        }

        EventChannel(flutterEngine.dartExecutor.binaryMessenger, EVENT_CHANNEL).setStreamHandler(
            object : EventChannel.StreamHandler {
                override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
                    eventSink = events
                    AuraVpnService.onLogCallback = { logMessage ->
                        runOnUiThread {
                            eventSink?.success(logMessage)
                        }
                    }
                }
                override fun onCancel(arguments: Any?) {
                    eventSink = null
                    AuraVpnService.onLogCallback = null
                }
            }
        )
    }

    private fun startVpnService() {
        val intent = Intent(this, AuraVpnService::class.java).apply {
            action = AuraVpnService.ACTION_START
        }
        startService(intent)
    }

    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode == VPN_REQUEST_CODE && resultCode == RESULT_OK) {
            startVpnService()
        }
    }
}