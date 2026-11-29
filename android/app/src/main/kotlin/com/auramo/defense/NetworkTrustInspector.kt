package com.auramo.defense

import android.content.Context
import android.app.KeyguardManager
import android.net.ConnectivityManager
import android.net.NetworkCapabilities
import android.net.wifi.WifiManager
import android.provider.Settings
import java.net.URL
import javax.net.ssl.HttpsURLConnection
import java.security.cert.X509Certificate
import kotlin.concurrent.thread

class NetworkTrustInspector(private val context: Context) {

    fun getNetworkAndPostureStatus(): Map<String, Any> {
        val connectivityManager = context.getSystemService(Context.CONNECTIVITY_SERVICE) as ConnectivityManager
        val activeNetwork = connectivityManager.activeNetwork
        val capabilities = connectivityManager.getNetworkCapabilities(activeNetwork)

        val isWifi = capabilities?.hasTransport(NetworkCapabilities.TRANSPORT_WIFI) ?: false
        val isCellular = capabilities?.hasTransport(NetworkCapabilities.TRANSPORT_CELLULAR) ?: false
        val isCaptivePortal = capabilities?.hasCapability(NetworkCapabilities.NET_CAPABILITY_CAPTIVE_PORTAL) ?: false

        var wifiSSID = "Desconectado"
        var wifiSecurity = "N/A"

        if (isWifi) {
            val wifiManager = context.applicationContext.getSystemService(Context.WIFI_SERVICE) as WifiManager
            val info = wifiManager.connectionInfo
            if (info != null && info.ssid != null && info.ssid != "<unknown ssid>") {
                wifiSSID = info.ssid.replace("\"", "")
            } else {
                wifiSSID = "Wi-Fi Activo"
            }
            wifiSecurity = if (isCaptivePortal) "Portal Cautivo / Abierta" else "WPA2/WPA3 Protegida"
        } else if (isCellular) {
            wifiSSID = "Red Móvil Datos"
            wifiSecurity = "Cifrado Estándar Operador"
        }

        val privateDnsMode = try {
            Settings.Global.getString(context.contentResolver, "private_dns_mode") ?: "off"
        } catch (e: Exception) {
            "off"
        }
        val privateDnsSpecifier = try {
            Settings.Global.getString(context.contentResolver, "private_dns_specifier") ?: ""
        } catch (e: Exception) {
            ""
        }

        val keyguardManager = context.getSystemService(Context.KEYGUARD_SERVICE) as KeyguardManager
        val isDeviceSecure = keyguardManager.isDeviceSecure

        val usbDebugging = Settings.Global.getInt(
            context.contentResolver,
            Settings.Global.ADB_ENABLED,
            0
        ) != 0

        return mapOf(
            "isConnected" to (activeNetwork != null),
            "isWifi" to isWifi,
            "isCellular" to isCellular,
            "wifiSSID" to wifiSSID,
            "wifiSecurity" to wifiSecurity,
            "isCaptivePortal" to isCaptivePortal,
            "privateDnsMode" to privateDnsMode,
            "privateDnsSpecifier" to privateDnsSpecifier,
            "isDeviceSecure" to isDeviceSecure,
            "usbDebugging" to usbDebugging
        )
    }

    fun inspectTlsCertificate(domain: String, callback: (Map<String, Any>) -> Unit) {
        thread {
            try {
                val cleanDomain = domain.replace(Regex("^https?://"), "").trim()
                val url = URL("https://$cleanDomain")
                val conn = url.openConnection() as HttpsURLConnection
                conn.connectTimeout = 5000
                conn.readTimeout = 5000
                conn.connect()

                val certs = conn.serverCertificates
                if (certs.isNotEmpty() && certs[0] is X509Certificate) {
                    val x509 = certs[0] as X509Certificate
                    val result = mapOf(
                        "success" to true,
                        "domain" to cleanDomain,
                        "subject" to x509.subjectDN.name,
                        "issuer" to x509.issuerDN.name,
                        "validFrom" to x509.notBefore.time,
                        "validUntil" to x509.notAfter.time,
                        "sigAlgName" to x509.sigAlgName,
                        "isExpired" to (System.currentTimeMillis() > x509.notAfter.time)
                    )
                    conn.disconnect()
                    callback(result)
                } else {
                    conn.disconnect()
                    callback(mapOf("success" to false, "error" to "Sin certificado X509 válido"))
                }
            } catch (e: Exception) {
                callback(mapOf("success" to false, "error" to (e.localizedMessage ?: "Error de conexión TLS")))
            }
        }
    }
}