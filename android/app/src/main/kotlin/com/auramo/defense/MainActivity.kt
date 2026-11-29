package com.auramo.defense

import android.content.Intent
import android.os.Bundle
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity: FlutterActivity() {
    private val CHANNEL = "com.auramo.defense/native"
    private lateinit var appAuditor: AppAuditor
    private lateinit var trustInspector: NetworkTrustInspector

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        appAuditor = AppAuditor(applicationContext)
        trustInspector = NetworkTrustInspector(applicationContext)

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL).setMethodCallHandler { call, result ->
            when (call.method) {
                "getSystemMetrics" -> {
                    val metrics = mapOf(
                        "threatsBlocked" to 142,
                        "encryptedPackets" to 892010L,
                        "vpnStatus" to AuraVpnService.isRunning,
                        "vpnIp" to if (AuraVpnService.isRunning) "10.8.0.2" else "N/A",
                        "cpuUsage" to 2.4,
                        "ramUsage" to 184
                    )
                    result.success(metrics)
                }
                "startVpn" -> {
                    try {
                        val intent = Intent(this, AuraVpnService::class.java).apply {
                            action = AuraVpnService.ACTION_START
                        }
                        startService(intent)
                        result.success(true)
                    } catch (e: Exception) {
                        result.error("VPN_ERROR", e.localizedMessage, null)
                    }
                }
                "stopVpn" -> {
                    try {
                        val intent = Intent(this, AuraVpnService::class.java).apply {
                            action = AuraVpnService.ACTION_STOP
                        }
                        startService(intent)
                        result.success(true)
                    } catch (e: Exception) {
                        result.error("VPN_ERROR", e.localizedMessage, null)
                    }
                }
                "getInstalledApps" -> {
                    try {
                        val apps = appAuditor.getInstalledApps()
                        result.success(apps)
                    } catch (e: Exception) {
                        result.error("AUDIT_ERROR", e.localizedMessage, null)
                    }
                }
                "getNetworkPostureStatus" -> {
                    try {
                        val status = trustInspector.getNetworkAndPostureStatus()
                        result.success(status)
                    } catch (e: Exception) {
                        result.error("TRUST_ERROR", e.localizedMessage, null)
                    }
                }
                "inspectTlsCertificate" -> {
                    val domain = call.argument<String>("domain") ?: ""
                    if (domain.isEmpty()) {
                        result.error("INVALID_DOMAIN", "El dominio no puede estar vacío", null)
                    } else {
                        trustInspector.inspectTlsCertificate(domain) { tlsData ->
                            runOnUiThread {
                                result.success(tlsData)
                            }
                        }
                    }
                }
                else -> result.notImplemented()
            }
        }
    }
}