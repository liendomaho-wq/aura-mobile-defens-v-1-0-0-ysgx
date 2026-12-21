package com.auramo.defense

import android.Manifest
import android.app.Activity
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.net.VpnService
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.provider.Settings
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.util.concurrent.Executors

class MainActivity : FlutterActivity() {
    private val CHANNEL = "com.auramo.defense/native"
    private val TELEMETRY_CHANNEL = "com.auramo.defense/network_telemetry"
    private val PREFS_NAME = "aura_mo_prefs"
    private val KEY_FORENSIC = "forensic_url_history"

    private val REQ_VPN_PERMISSION = 1001
    private val REQ_PICK_FILE = 1002
    private val REQ_WIFI_PERMISSIONS = 1003
    private val REQ_NOTIFICATIONS = 1004

    private var pendingVpnResult: MethodChannel.Result? = null
    private var pendingFileResult: MethodChannel.Result? = null
    private var pendingWifiPermissionResult: MethodChannel.Result? = null
    private val executor = Executors.newCachedThreadPool()
    private val mainHandler = Handler(Looper.getMainLooper())
    private var telemetryRunnable: Runnable? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        AuraVpnService.loadPrefs(this)

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "getSystemTelemetry" -> {
                        executor.execute {
                            val telemetry = buildCompositeTelemetry()
                            runOnUiThread { result.success(telemetry) }
                        }
                    }

                    "isVpnActive" -> {
                        result.success(AuraVpnService.isTunnelEstablished())
                    }

                    "startVpnService", "startVpn" -> {
                        requestNotificationPermissionIfNeeded()
                        val prepIntent = VpnService.prepare(this)
                        if (prepIntent != null) {
                            pendingVpnResult = result
                            startActivityForResult(prepIntent, REQ_VPN_PERMISSION)
                        } else {
                            startVpnAndReply(result)
                        }
                    }

                    "stopVpnService", "stopVpn" -> {
                        AuraVpnService.requestStop(this)
                        executor.execute {
                            val deadline = System.currentTimeMillis() + 3000
                            while (AuraVpnService.isTunnelEstablished() &&
                                System.currentTimeMillis() < deadline
                            ) {
                                Thread.sleep(50)
                            }
                            val stopped = !AuraVpnService.isTunnelEstablished()
                            runOnUiThread { result.success(stopped) }
                        }
                    }

                    "getVpnRules" -> {
                        result.success(AuraVpnService.getRulesSnapshot(this))
                    }

                    "addCustomBlockedDomain" -> {
                        val domain = call.argument<String>("domain") ?: ""
                        AuraVpnService.saveCustomRule(this, domain, isBlock = true, add = true)
                        result.success(true)
                    }

                    "removeCustomBlockedDomain" -> {
                        val domain = call.argument<String>("domain") ?: ""
                        AuraVpnService.saveCustomRule(this, domain, isBlock = true, add = false)
                        result.success(true)
                    }

                    "addCustomAllowedDomain" -> {
                        val domain = call.argument<String>("domain") ?: ""
                        AuraVpnService.saveCustomRule(this, domain, isBlock = false, add = true)
                        result.success(true)
                    }

                    "removeCustomAllowedDomain" -> {
                        val domain = call.argument<String>("domain") ?: ""
                        AuraVpnService.saveCustomRule(this, domain, isBlock = false, add = false)
                        result.success(true)
                    }

                    "setUpstreamDns" -> {
                        val ip = call.argument<String>("dnsIp") ?: "1.1.1.1"
                        AuraVpnService.setUpstream(this, ip)
                        result.success(true)
                    }

                    "clearDnsLogs" -> {
                        AuraVpnService.clearLogs()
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
                        } else false
                        result.success(ok)
                    }

                    "openSystemSettings" -> {
                        val target = call.argument<String>("target") ?: ""
                        result.success(launchSystemSettings(target))
                    }

                    "getNetworkPostureStatus", "inspectNetworkTrust" -> {
                        executor.execute {
                            val status = NetworkTrustInspector(this).getNetworkAndPostureStatus()
                            runOnUiThread { result.success(status) }
                        }
                    }

                    "getWifiPermissionStatus" -> {
                        result.success(wifiPermissionStatus())
                    }

                    "requestWifiPermissions" -> {
                        val missing = missingWifiPermissions()
                        if (missing.isEmpty()) {
                            result.success(wifiPermissionStatus())
                        } else {
                            pendingWifiPermissionResult = result
                            requestPermissions(missing.toTypedArray(), REQ_WIFI_PERMISSIONS)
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

                    "getForensicHistory" -> {
                        val prefs = getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
                        result.success(prefs.getString(KEY_FORENSIC, "[]") ?: "[]")
                    }

                    "saveForensicHistory" -> {
                        val jsonStr = call.argument<String>("json") ?: "[]"
                        getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
                            .edit()
                            .putString(KEY_FORENSIC, jsonStr)
                            .apply()
                        result.success(true)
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
                            val active = AuraVpnService.isTunnelEstablished()
                            events?.success(
                                mapOf(
                                    "queries" to AuraVpnService.totalQueriesCount.toInt(),
                                    "blocked" to AuraVpnService.blockedDomainsCount.toInt(),
                                    "upstreamDns" to AuraVpnService.upstreamDnsIp,
                                    "status" to if (active) "ACTIVE" else "INACTIVE",
                                    "tunnelEstablished" to active,
                                    "lastStartError" to (AuraVpnService.lastStartError ?: ""),
                                    "recentLogs" to AuraVpnService.getRecentLogsList()
                                )
                            )
                            mainHandler.postDelayed(this, 1200)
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

    private fun startVpnAndReply(result: MethodChannel.Result) {
        executor.execute {
            val ok = AuraVpnService.startAndWait(this, 8000)
            val payload = mapOf(
                "started" to ok,
                "tunnelEstablished" to AuraVpnService.isTunnelEstablished(),
                "error" to (AuraVpnService.lastStartError ?: if (ok) "" else "La interfaz TUN no quedó activa")
            )
            runOnUiThread { result.success(payload) }
        }
    }

    private fun requestNotificationPermissionIfNeeded() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            if (checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) !=
                PackageManager.PERMISSION_GRANTED
            ) {
                requestPermissions(arrayOf(Manifest.permission.POST_NOTIFICATIONS), REQ_NOTIFICATIONS)
            }
        }
    }

    private fun missingWifiPermissions(): List<String> {
        val needed = mutableListOf(
            Manifest.permission.ACCESS_FINE_LOCATION,
            Manifest.permission.ACCESS_COARSE_LOCATION
        )
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            needed.add(Manifest.permission.NEARBY_WIFI_DEVICES)
        }
        return needed.filter {
            checkSelfPermission(it) != PackageManager.PERMISSION_GRANTED
        }
    }

    private fun wifiPermissionStatus(): Map<String, Any> {
        val location = checkSelfPermission(Manifest.permission.ACCESS_FINE_LOCATION) ==
            PackageManager.PERMISSION_GRANTED ||
            checkSelfPermission(Manifest.permission.ACCESS_COARSE_LOCATION) ==
            PackageManager.PERMISSION_GRANTED
        val nearby = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            checkSelfPermission(Manifest.permission.NEARBY_WIFI_DEVICES) ==
                PackageManager.PERMISSION_GRANTED
        } else {
            true
        }
        return mapOf(
            "available" to true,
            "locationGranted" to location,
            "nearbyWifiGranted" to nearby,
            "wifiPermissionGranted" to (location || nearby),
            "needsNearbyWifi" to (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU)
        )
    }

    private fun buildCompositeTelemetry(): Map<String, Any> {
        val rooted = checkReadOnlyRootSignals()
        val vpnActive = AuraVpnService.isTunnelEstablished()
        val posture = NetworkTrustInspector(this).getNetworkAndPostureStatus()
        val deviceSecure = posture["isDeviceSecure"] == true
        val adbEnabled = posture["usbDebugging"] == true
        val captive = posture["isCaptivePortal"] == true
        val proxy = posture["httpProxy"]?.toString() ?: "Ninguno"
        val hasProxy = proxy != "Ninguno" && proxy.isNotEmpty()
        val privateDnsMode = posture["privateDnsMode"]?.toString() ?: "off"

        var score = 100
        if (rooted) score -= 35
        if (!deviceSecure) score -= 20
        if (adbEnabled) score -= 12
        if (captive) score -= 10
        if (hasProxy) score -= 15
        if (!vpnActive && privateDnsMode == "off") score -= 8
        score = score.coerceIn(10, 100)

        val checks = listOf(
            mapOf(
                "id" to "lock",
                "title" to if (deviceSecure) "Bloqueo de pantalla activo" else "Sin bloqueo PIN / Biometría",
                "detail" to if (deviceSecure) "Protección criptográfica de pantalla habilitada" else "Toca para configurar PIN o biometría en Ajustes",
                "ok" to deviceSecure,
                "actionType" to "security"
            ),
            mapOf(
                "id" to "adb",
                "title" to if (adbEnabled) "Depuración USB (ADB) activa" else "Depuración USB (ADB) desactivada",
                "detail" to if (adbEnabled) "Riesgo si conectas a PCs desconocidos — toca para ajustar" else "Puerto protegido frente a acceso ADB físico",
                "ok" to !adbEnabled,
                "actionType" to "developer"
            ),
            mapOf(
                "id" to "dns",
                "title" to if (vpnActive) "Cortafuegos DNS Aura activo" else if (privateDnsMode != "off") "DNS Privado DoT activo" else "Tráfico DNS sin cifrado/filtro",
                "detail" to if (vpnActive) "Túnel TUN establecido · filtrando hacia ${AuraVpnService.upstreamDnsIp}" else if (privateDnsMode != "off") "Modo $privateDnsMode activo en Android" else "Toca para encender Red VPN local",
                "ok" to (vpnActive || privateDnsMode != "off"),
                "actionType" to "vpn"
            ),
            mapOf(
                "id" to "net",
                "title" to if (hasProxy || captive) "Alerta en red actual" else "Red y Proxy limpios",
                "detail" to if (hasProxy) "Proxy HTTP activo ($proxy)" else if (captive) "Red con portal cautivo detectado" else "Sin proxy HTTP silencioso ni portal cautivo",
                "ok" to (!hasProxy && !captive),
                "actionType" to "wifi"
            )
        )

        return mapOf(
            "available" to true,
            "threatScore" to score,
            "isRooted" to rooted,
            "vpnActive" to vpnActive,
            "tunnelEstablished" to vpnActive,
            "nodesMonitored" to AuraVpnService.totalQueriesCount.toInt(),
            "totalQueries" to AuraVpnService.totalQueriesCount.toInt(),
            "blockedQueries" to AuraVpnService.blockedDomainsCount.toInt(),
            "securityPatch" to Build.VERSION.SECURITY_PATCH,
            "adbEnabled" to adbEnabled,
            "privateDnsMode" to privateDnsMode,
            "deviceSecure" to deviceSecure,
            "checks" to checks
        )
    }

    private fun launchSystemSettings(target: String): Boolean {
        val action = when (target) {
            "wifi" -> Settings.ACTION_WIFI_SETTINGS
            "network", "dns" -> Settings.ACTION_WIRELESS_SETTINGS
            "security" -> Settings.ACTION_SECURITY_SETTINGS
            "developer" -> Settings.ACTION_APPLICATION_DEVELOPMENT_SETTINGS
            "vpn" -> Settings.ACTION_VPN_SETTINGS
            "location" -> Settings.ACTION_LOCATION_SOURCE_SETTINGS
            "app" -> Settings.ACTION_APPLICATION_DETAILS_SETTINGS
            else -> Settings.ACTION_SETTINGS
        }
        return try {
            val intent = Intent(action).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            if (target == "app") {
                intent.data = android.net.Uri.fromParts("package", packageName, null)
            }
            startActivity(intent)
            true
        } catch (_: Exception) {
            try {
                startActivity(Intent(Settings.ACTION_SETTINGS).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
                true
            } catch (_: Exception) {
                false
            }
        }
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
            if (resultCode == Activity.RESULT_OK && cb != null) {
                startVpnAndReply(cb)
            } else {
                cb?.success(
                    mapOf(
                        "started" to false,
                        "tunnelEstablished" to false,
                        "error" to "Permiso VPN denegado por el usuario"
                    )
                )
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

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode == REQ_WIFI_PERMISSIONS) {
            val cb = pendingWifiPermissionResult
            pendingWifiPermissionResult = null
            cb?.success(wifiPermissionStatus())
        }
    }
}
