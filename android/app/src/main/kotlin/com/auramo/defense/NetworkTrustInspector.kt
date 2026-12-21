package com.auramo.defense

import android.Manifest
import android.app.KeyguardManager
import android.content.Context
import android.content.pm.PackageManager
import android.net.ConnectivityManager
import android.net.Network
import android.net.NetworkCapabilities
import android.net.wifi.WifiInfo
import android.net.wifi.WifiManager
import android.os.Build
import android.provider.Settings
import java.net.Inet4Address
import java.net.URL
import java.security.MessageDigest
import java.security.cert.X509Certificate
import javax.net.ssl.HttpsURLConnection
import kotlin.concurrent.thread

class NetworkTrustInspector(private val context: Context) {

    @Suppress("DEPRECATION")
    fun getNetworkAndPostureStatus(): Map<String, Any> {
        val cm = context.getSystemService(Context.CONNECTIVITY_SERVICE) as ConnectivityManager
        val vpnActive = AuraVpnService.isTunnelEstablished()
        val physicalNetwork = findUnderlyingNetwork(cm)
        val capabilities = physicalNetwork?.let { cm.getNetworkCapabilities(it) }
        val linkProps = physicalNetwork?.let { cm.getLinkProperties(it) }

        val isWifi = capabilities?.hasTransport(NetworkCapabilities.TRANSPORT_WIFI) ?: false
        val isCellular = capabilities?.hasTransport(NetworkCapabilities.TRANSPORT_CELLULAR) ?: false
        val isCaptivePortal = capabilities?.hasCapability(NetworkCapabilities.NET_CAPABILITY_CAPTIVE_PORTAL) ?: false
        val isConnected = physicalNetwork != null &&
            (capabilities?.hasCapability(NetworkCapabilities.NET_CAPABILITY_INTERNET) == true)

        val locationGranted = hasPermission(Manifest.permission.ACCESS_FINE_LOCATION) ||
            hasPermission(Manifest.permission.ACCESS_COARSE_LOCATION)
        val nearbyGranted = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            hasPermission(Manifest.permission.NEARBY_WIFI_DEVICES)
        } else {
            true
        }
        val wifiPermissionGranted = locationGranted || nearbyGranted

        var wifiSSID = if (isConnected) "No disponible" else "Desconectado"
        var wifiSecurity = "N/A"
        var wifiFreqMhz = 0
        var wifiLinkMbps = 0
        var ssidAvailable = false
        var bssid: String? = null

        if (isWifi) {
            val wifiManager = context.applicationContext.getSystemService(Context.WIFI_SERVICE) as WifiManager
            val wifiInfo = readWifiInfo(capabilities, wifiManager)
            val rawSsid = wifiInfo?.ssid?.trim('"')
            if (!rawSsid.isNullOrBlank() && rawSsid != "<unknown ssid>" && rawSsid != "0x") {
                wifiSSID = rawSsid
                ssidAvailable = true
            } else if (!wifiPermissionGranted) {
                wifiSSID = "SSID oculto: concede ubicación o Wi-Fi cercano"
            } else {
                wifiSSID = "SSID no disponible"
            }
            wifiFreqMhz = wifiInfo?.frequency ?: 0
            wifiLinkMbps = wifiInfo?.linkSpeed ?: 0
            bssid = wifiInfo?.bssid

            val securityType = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                try {
                    wifiInfo?.currentSecurityType
                } catch (_: Exception) {
                    null
                }
            } else {
                null
            }
            val capabilitiesScan = scanCapabilities(wifiManager, bssid, wifiSSID, ssidAvailable)
            wifiSecurity = WifiSecurityParser.resolve(securityType, capabilitiesScan)
            if (isCaptivePortal && wifiSecurity == "Abierta") {
                wifiSecurity = "Abierta / Portal cautivo"
            }
        } else if (isCellular) {
            wifiSSID = "Red Móvil Datos"
            wifiSecurity = "Cifrado de operador (no Wi-Fi)"
        }

        val localIp = linkProps?.linkAddresses
            ?.map { it.address }
            ?.firstOrNull { it is Inet4Address && !it.isLoopbackAddress }
            ?.hostAddress ?: "N/A"

        val gatewayIp = linkProps?.routes
            ?.firstOrNull { it.isDefaultRoute && it.gateway != null }
            ?.gateway?.hostAddress ?: "N/A"

        val dnsServers = linkProps?.dnsServers
            ?.mapNotNull { it.hostAddress } ?: emptyList()

        val proxyInfo = cm.defaultProxy
        val httpProxy = if (proxyInfo != null && !proxyInfo.host.isNullOrEmpty()) {
            "${proxyInfo.host}:${proxyInfo.port}"
        } else {
            "Ninguno"
        }

        val privateDnsMode = try {
            Settings.Global.getString(context.contentResolver, "private_dns_mode") ?: "off"
        } catch (_: Exception) {
            "off"
        }
        val privateDnsSpecifier = try {
            Settings.Global.getString(context.contentResolver, "private_dns_specifier") ?: ""
        } catch (_: Exception) {
            ""
        }

        val keyguardManager = context.getSystemService(Context.KEYGUARD_SERVICE) as KeyguardManager
        val isDeviceSecure = keyguardManager.isDeviceSecure

        val usbDebugging = Settings.Global.getInt(
            context.contentResolver,
            Settings.Global.ADB_ENABLED,
            0
        ) != 0

        val devOptionsEnabled = Settings.Global.getInt(
            context.contentResolver,
            Settings.Global.DEVELOPMENT_SETTINGS_ENABLED,
            0
        ) != 0

        return mapOf(
            "available" to true,
            "isConnected" to isConnected,
            "isWifi" to isWifi,
            "isCellular" to isCellular,
            "wifiSSID" to wifiSSID,
            "wifiSecurity" to wifiSecurity,
            "wifiFreqMhz" to wifiFreqMhz,
            "wifiLinkMbps" to wifiLinkMbps,
            "ssidAvailable" to ssidAvailable,
            "wifiPermissionGranted" to wifiPermissionGranted,
            "locationPermissionGranted" to locationGranted,
            "nearbyWifiPermissionGranted" to nearbyGranted,
            "vpnActive" to vpnActive,
            "inspectedPhysicalNetwork" to (physicalNetwork != null),
            "localIp" to localIp,
            "gatewayIp" to gatewayIp,
            "dnsServers" to dnsServers,
            "httpProxy" to httpProxy,
            "isCaptivePortal" to isCaptivePortal,
            "privateDnsMode" to privateDnsMode,
            "privateDnsSpecifier" to privateDnsSpecifier,
            "isDeviceSecure" to isDeviceSecure,
            "usbDebugging" to usbDebugging,
            "devOptionsEnabled" to devOptionsEnabled,
            "securityPatch" to Build.VERSION.SECURITY_PATCH
        )
    }

    fun inspectTlsCertificate(domain: String, callback: (Map<String, Any>) -> Unit) {
        thread {
            try {
                val cleanDomain = domain
                    .replace(Regex("^https?://"), "")
                    .split("/")
                    .first()
                    .trim()
                val url = URL("https://$cleanDomain")
                val conn = url.openConnection() as HttpsURLConnection
                conn.connectTimeout = 5000
                conn.readTimeout = 5000
                conn.connect()

                val certs = conn.serverCertificates
                if (certs.isNotEmpty() && certs[0] is X509Certificate) {
                    val x509 = certs[0] as X509Certificate
                    val digest = MessageDigest.getInstance("SHA-256").digest(x509.encoded)
                    val fingerprint = digest.joinToString(":") { "%02X".format(it) }
                    val nowMs = System.currentTimeMillis()
                    val daysRemaining = ((x509.notAfter.time - nowMs) / 86_400_000L).toInt()
                    val result = mapOf(
                        "success" to true,
                        "domain" to cleanDomain,
                        "cipherSuite" to (conn.cipherSuite ?: "N/A"),
                        "sha256Fingerprint" to fingerprint,
                        "subject" to x509.subjectDN.name,
                        "issuer" to x509.issuerDN.name,
                        "validFrom" to x509.notBefore.time,
                        "validUntil" to x509.notAfter.time,
                        "daysRemaining" to daysRemaining,
                        "sigAlgName" to x509.sigAlgName,
                        "isExpired" to (nowMs > x509.notAfter.time)
                    )
                    conn.disconnect()
                    callback(result)
                } else {
                    conn.disconnect()
                    callback(mapOf("success" to false, "error" to "Sin certificado X509 válido"))
                }
            } catch (e: Exception) {
                callback(
                    mapOf(
                        "success" to false,
                        "error" to (e.localizedMessage ?: "Error de conexión TLS")
                    )
                )
            }
        }
    }

    @Suppress("DEPRECATION")
    private fun findUnderlyingNetwork(cm: ConnectivityManager): Network? {
        var wifi: Network? = null
        var cellular: Network? = null
        var other: Network? = null
        for (network in cm.allNetworks) {
            val caps = cm.getNetworkCapabilities(network) ?: continue
            if (caps.hasTransport(NetworkCapabilities.TRANSPORT_VPN)) continue
            if (!caps.hasCapability(NetworkCapabilities.NET_CAPABILITY_INTERNET) &&
                !caps.hasCapability(NetworkCapabilities.NET_CAPABILITY_VALIDATED)
            ) {
                continue
            }
            when {
                caps.hasTransport(NetworkCapabilities.TRANSPORT_WIFI) -> wifi = network
                caps.hasTransport(NetworkCapabilities.TRANSPORT_CELLULAR) -> cellular = network
                else -> if (other == null) other = network
            }
        }
        if (wifi != null) return wifi
        if (cellular != null) return cellular
        if (other != null) return other

        val active = cm.activeNetwork ?: return null
        val activeCaps = cm.getNetworkCapabilities(active)
        return if (activeCaps?.hasTransport(NetworkCapabilities.TRANSPORT_VPN) == true) {
            null
        } else {
            active
        }
    }

    @Suppress("DEPRECATION")
    private fun readWifiInfo(capabilities: NetworkCapabilities?, wifiManager: WifiManager): WifiInfo? {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            val transport = capabilities?.transportInfo
            if (transport is WifiInfo) return transport
        }
        return try {
            wifiManager.connectionInfo
        } catch (_: Exception) {
            null
        }
    }

    @Suppress("DEPRECATION")
    private fun scanCapabilities(
        wifiManager: WifiManager,
        bssid: String?,
        ssid: String,
        ssidAvailable: Boolean
    ): String? {
        return try {
            val results = wifiManager.scanResults ?: return null
            val match = results.firstOrNull { scan ->
                (!bssid.isNullOrBlank() && scan.BSSID.equals(bssid, ignoreCase = true)) ||
                    (ssidAvailable && scan.SSID == ssid)
            }
            match?.capabilities
        } catch (_: Exception) {
            null
        }
    }

    private fun hasPermission(permission: String): Boolean {
        return context.checkSelfPermission(permission) == PackageManager.PERMISSION_GRANTED
    }
}
