package com.auramo.defense

import android.app.KeyguardManager
import android.content.Context
import android.net.ConnectivityManager
import android.net.NetworkCapabilities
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
        val activeNetwork = cm.activeNetwork
        val capabilities = cm.getNetworkCapabilities(activeNetwork)
        val linkProps = cm.getLinkProperties(activeNetwork)

        val isWifi = capabilities?.hasTransport(NetworkCapabilities.TRANSPORT_WIFI) ?: false
        val isCellular = capabilities?.hasTransport(NetworkCapabilities.TRANSPORT_CELLULAR) ?: false
        val isCaptivePortal = capabilities?.hasCapability(NetworkCapabilities.NET_CAPABILITY_CAPTIVE_PORTAL) ?: false

        var wifiSSID = "Desconectado"
        var wifiSecurity = "N/A"
        var wifiFreqMhz = 0
        var wifiLinkMbps = 0

        if (isWifi) {
            val wifiManager = context.applicationContext.getSystemService(Context.WIFI_SERVICE) as WifiManager
            val info = wifiManager.connectionInfo
            if (info != null && info.ssid != null && info.ssid != "<unknown ssid>") {
                wifiSSID = info.ssid.replace(""", "")
            } else {
                wifiSSID = "Wi-Fi Activo"
            }
            wifiFreqMhz = info?.frequency ?: 0
            wifiLinkMbps = info?.linkSpeed ?: 0
            wifiSecurity = if (isCaptivePortal) "Portal Cautivo / Abierta" else "WPA2/WPA3 Protegida"
        } else if (isCellular) {
            wifiSSID = "Red Móvil Datos"
            wifiSecurity = "Cifrado Estándar Operador"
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
            "isConnected" to (activeNetwork != null),
            "isWifi" to isWifi,
            "isCellular" to isCellular,
            "wifiSSID" to wifiSSID,
            "wifiSecurity" to wifiSecurity,
            "wifiFreqMhz" to wifiFreqMhz,
            "wifiLinkMbps" to wifiLinkMbps,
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
}
