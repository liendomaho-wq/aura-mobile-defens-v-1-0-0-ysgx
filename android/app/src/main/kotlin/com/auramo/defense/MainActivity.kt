package com.auramo.defense

import android.content.Intent
import android.net.VpnService
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import io.flutter.embedding.android.FlutterActivity

class MainActivity: FlutterActivity() {
    private val CHANNEL = "com.auramo.defense/native"
    private val REQUEST_VPN = 1001
    private var pendingResult: MethodChannel.Result? = null
    private lateinit var appAuditor: AppAuditor

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        appAuditor = AppAuditor(context)

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL).setMethodCallHandler { call, result ->
            when (call.method) {
                "getEnginePulse" -> {
                    val pulseData = mapOf(
                        "status" to "ACTIVE",
                        "integrityScore" to 98,
                        "activeThreats" to 0,
                        "nodesMonitored" to 142,
                        "vpnStatus" to if (AuraVpnService.isRunning) "PROTECTED" else "DISCONNECTED"
                    )
                    result.success(pulseData)
                }
                "startVpn" -> {
                    val intent = VpnService.prepare(context)
                    if (intent != null) {
                        pendingResult = result
                        startActivityForResult(intent, REQUEST_VPN)
                    } else {
                        startVpnService()
                        result.success(true)
                    }
                }
                "stopVpn" -> {
                    stopVpnService()
                    result.success(true)
                }
                "getVpnState" -> {
                    result.success(AuraVpnService.isRunning)
                }
                "getAuditApps" -> {
                    try {
                        val apps = appAuditor.getInstalledApps()
                        result.success(apps)
                    } catch (e: Exception) {
                        result.error("AUDIT_ERROR", e.message, null)
                    }
                }
                "openAppSettings" -> {
                    val packageName = call.argument<String>("packageName")
                    if (packageName != null) {
                        val opened = appAuditor.openAppSettings(packageName)
                        result.success(opened)
                    } else {
                        result.error("INVALID_PACKAGE", "Package name is required", null)
                    }
                }
                else -> result.notImplemented()
            }
        }
    }

    private fun startVpnService() {
        val intent = Intent(context, AuraVpnService::class.java).apply {
            action = AuraVpnService.ACTION_CONNECT
        }
        context.startService(intent)
    }

    private fun stopVpnService() {
        val intent = Intent(context, AuraVpnService::class.java).apply {
            action = AuraVpnService.ACTION_DISCONNECT
        }
        context.startService(intent)
    }

    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode == REQUEST_VPN) {
            if (resultCode == RESULT_OK) {
                startVpnService()
                pendingResult?.success(true)
            } else {
                pendingResult?.success(false)
            }
            pendingResult = null
        }
    }
}