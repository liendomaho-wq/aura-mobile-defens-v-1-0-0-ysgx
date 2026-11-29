package com.auramo.defense

import android.app.Activity
import android.content.Intent
import android.net.VpnService
import android.os.Build
import android.os.Handler
import android.os.Looper
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.util.concurrent.Executors

class MainActivity : FlutterActivity() {
    private val CHANNEL = "com.auramo.defense/native"
    private val TELEMETRY_CHANNEL = "com.auramo.defense/network_telemetry"

    private val REQ_VPN_PERMISSION = 1001
    private val REQ_PICK_FILE = 1002

    private var pendingVpnResult: MethodChannel.Result? = null
    private var pendingFileResult: MethodChannel.Result? = null
    private val executor = Executors.newCachedThreadPool()
    private val mainHandler = Handler(Looper.getMainLooper())
    private var telemetryRunnable: Runnable? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "getSystemTelemetry" -> {
                        val rooted = checkReadOnlyRootSignals()
                        val vpnActive = AuraVpnService.isRunningActive
                        val score = if (rooted) 65 else if (vpnActive) 99 else 95
                        result.success(
                            mapOf(
                                "threatScore" to score,
                                "isRooted" to rooted,
                                "vpnActive" to vpnActive,
                                "nodesMonitored" to AuraVpnService.totalQueriesCount.toInt()
                            )
                        )
                    }

                    "isVpnActive" -> {
                        result.success(AuraVpnService.isRunningActive)
                    }

                    "startVpnService", "startVpn" -> {
                        val prepIntent = VpnService.prepare(this)
                        if (prepIntent != null) {
                            pendingVpnResult = result
                            startActivityForResult(prepIntent, REQ_VPN_PERMISSION)
                        } else {
                            startService(Intent(this, AuraVpnService::class.java))
                            result.success(true)
                        }
                    }

                    "stopVpnService", "stopVpn" -> {
                        val stopIntent = Intent(this, AuraVpnService::class.java).apply {
                            action = "STOP"
                        }
                        startService(stopIntent)
                        result.success(true)
                    }

                    "getInstalledApps", "fetchInstalledApps" -> {
                        executor.execute {
                            val apps = AppAuditor(this).getInstalledApps()
                            runOnUiThread { result.success(apps) }
                        }
                    }

                    "openAppSettings" -> {
                        val pkg = call.argument<String>("packageName") ?: ""
                        val ok = if (pkg.isNotEmpty()) {
                            AppAuditor(this).openAppSettings(pkg)
                        } else {
                            false
                        }
                        result.success(ok)
                    }

                    "getNetworkPostureStatus", "inspectNetworkTrust" -> {
                        executor.execute {
                            val status = NetworkTrustInspector(this).getNetworkAndPostureStatus()
                            runOnUiThread { result.success(status) }
                        }
                    }

                    "inspectTlsCertificate" -> {
                        val domain = call.argument<String>("domain") ?: ""
                        if (domain.isEmpty()) {
                            result.success(mapOf("success" to false, "error" to "Dominio vacío"))
                        } else {
                            NetworkTrustInspector(this).inspectTlsCertificate(domain) { res ->
                                runOnUiThread { result.success(res) }
                            }
                        }
                    }

                    "pickAndInspectFile" -> {
                        pendingFileResult = result
                        val intent = Intent(Intent.ACTION_OPEN_DOCUMENT).apply {
                            addCategory(Intent.CATEGORY_OPENABLE)
                            type = "*/*"
                        }
                        startActivityForResult(intent, REQ_PICK_FILE)
                    }

                    else -> result.notImplemented()
                }
            }

        EventChannel(flutterEngine.dartExecutor.binaryMessenger, TELEMETRY_CHANNEL)
            .setStreamHandler(object : EventChannel.StreamHandler {
                override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
                    telemetryRunnable?.let { mainHandler.removeCallbacks(it) }
                    val runnable = object : Runnable {
                        override fun run() {
                            events?.success(
                                mapOf(
                                    "queries" to AuraVpnService.totalQueriesCount.toInt(),
                                    "blocked" to AuraVpnService.blockedDomainsCount.toInt(),
                                    "status" to if (AuraVpnService.isRunningActive) "ACTIVE" else "INACTIVE"
                                )
                            )
                            mainHandler.postDelayed(this, 1500)
                        }
                    }
                    telemetryRunnable = runnable
                    mainHandler.post(runnable)
                }

                override fun onCancel(arguments: Any?) {
                    telemetryRunnable?.let { mainHandler.removeCallbacks(it) }
                    telemetryRunnable = null
                }
            })
    }

    private fun checkReadOnlyRootSignals(): Boolean {
        val tags = Build.TAGS
        if (tags != null && tags.contains("test-keys")) return true
        val paths = arrayOf("/system/app/Superuser.apk", "/system/xbin/su", "/sbin/su")
        return paths.any {
            try {
                File(it).exists()
            } catch (_: Exception) {
                false
            }
        }
    }

    @Suppress("DEPRECATION")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode == REQ_VPN_PERMISSION) {
            val cb = pendingVpnResult
            pendingVpnResult = null
            if (resultCode == Activity.RESULT_OK) {
                startService(Intent(this, AuraVpnService::class.java))
                cb?.success(true)
            } else {
                cb?.success(false)
            }
        } else if (requestCode == REQ_PICK_FILE) {
            val cb = pendingFileResult
            pendingFileResult = null
            val uri = data?.data
            if (resultCode == Activity.RESULT_OK && uri != null) {
                executor.execute {
                    val info = FileAndApkInspector(this).inspectUri(uri)
                    runOnUiThread { cb?.success(info) }
                }
            } else {
                cb?.success(null)
            }
        }
    }
}
