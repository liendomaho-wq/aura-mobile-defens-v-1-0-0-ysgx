package com.auramo.defense

import android.content.Context
import android.content.Intent
import android.net.VpnService
import android.os.ParcelFileDescriptor
import android.util.Log
import java.io.FileInputStream
import java.io.FileOutputStream
import java.net.DatagramPacket
import java.net.DatagramSocket
import java.net.InetAddress
import java.util.concurrent.ConcurrentLinkedDeque
import java.util.concurrent.Executors

class AuraVpnService : VpnService() {
    private var vpnInterface: ParcelFileDescriptor? = null
    @Volatile
    private var isRunning = false
    private val readExecutor = Executors.newSingleThreadExecutor()
    private val dnsExecutor = Executors.newFixedThreadPool(4)
    private val writeLock = Any()

    companion object {
        private const val PREFS_NAME = "aura_mo_prefs"
        private const val KEY_BLOCKED = "custom_blocked_domains"
        private const val KEY_ALLOWED = "custom_allowed_domains"
        private const val KEY_UPSTREAM = "upstream_dns"

        @Volatile
        var isRunningActive = false
        var instance: AuraVpnService? = null
        @Volatile
        var blockedDomainsCount = 0L
        @Volatile
        var totalQueriesCount = 0L
        @Volatile
        var upstreamDnsIp = "1.1.1.1"

        val customBlocked = linkedSetOf<String>()
        val customAllowed = linkedSetOf<String>()
        val recentLogs = ConcurrentLinkedDeque<Map<String, Any>>()

        val builtInBlockList = setOf(
            "tracking.example.com",
            "ads.malware-domain.org",
            "telemetry.badapp.io",
            "phishing.test.net",
            "doubleclick.net",
            "adservice.google.com",
            "pagead2.googlesyndication.com",
            "googlesyndication.com",
            "google-analytics.com",
            "app-measurement.com",
            "mixpanel.com",
            "api.mixpanel.com",
            "amplitude.com",
            "api.amplitude.com",
            "appsflyer.com",
            "launches.appsflyer.com",
            "adjust.com",
            "app.adjust.com",
            "branch.io",
            "api.branch.io",
            "onesignal.com",
            "bugsnag.com",
            "sentry.io",
            "pixel.facebook.com",
            "an.facebook.com",
            "ads.tiktok.com",
            "analytics.tiktok.com",
            "log.tiktokv.com",
            "ads.twitter.com",
            "analytics.twitter.com",
            "ads.yahoo.com",
            "metrics.icloud.com",
            "telemetry.xiaomi.com",
            "tracking.miui.com",
            "data.mistat.xiaomi.com",
            "sdkconfig.ad.xiaomi.com",
            "ad.doubleclick.net",
            "stats.g.doubleclick.net",
            "pubads.g.doubleclick.net",
            "securepubads.g.doubleclick.net",
            "ads.pubmatic.com",
            "openx.net",
            "rubiconproject.com",
            "criteo.com",
            "taboola.com",
            "outbrain.com",
            "scorecardresearch.com",
            "quantserve.com",
            "moatads.com",
            "chartboost.com",
            "unityads.unity3d.com",
            "vungle.com",
            "applovin.com",
            "inmobi.com",
            "mopub.com",
            "flurry.com",
            "crashlytics.com",
            "coinhive.com",
            "coin-hive.com",
            "cryptoloot.pro",
            "authedmine.com"
        )

        fun loadPrefs(context: Context) {
            val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            synchronized(this) {
                customBlocked.clear()
                customBlocked.addAll(prefs.getStringSet(KEY_BLOCKED, emptySet()) ?: emptySet())
                customAllowed.clear()
                customAllowed.addAll(prefs.getStringSet(KEY_ALLOWED, emptySet()) ?: emptySet())
                upstreamDnsIp = prefs.getString(KEY_UPSTREAM, "1.1.1.1") ?: "1.1.1.1"
            }
        }

        fun saveCustomRule(context: Context, domain: String, isBlock: Boolean, add: Boolean) {
            val clean = domain.trim().lowercase()
            if (clean.isEmpty()) return
            loadPrefs(context)
            val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            synchronized(this) {
                if (isBlock) {
                    if (add) {
                        customBlocked.add(clean)
                        customAllowed.remove(clean)
                    } else {
                        customBlocked.remove(clean)
                    }
                } else {
                    if (add) {
                        customAllowed.add(clean)
                        customBlocked.remove(clean)
                    } else {
                        customAllowed.remove(clean)
                    }
                }
                prefs.edit()
                    .putStringSet(KEY_BLOCKED, customBlocked.toSet())
                    .putStringSet(KEY_ALLOWED, customAllowed.toSet())
                    .apply()
            }
        }

        fun setUpstream(context: Context, ip: String) {
            val allowedIps = setOf("1.1.1.1", "1.1.1.2", "9.9.9.9")
            val chosen = if (allowedIps.contains(ip)) ip else "1.1.1.1"
            upstreamDnsIp = chosen
            context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
                .edit()
                .putString(KEY_UPSTREAM, chosen)
                .apply()
        }

        fun getRulesSnapshot(context: Context): Map<String, Any> {
            loadPrefs(context)
            synchronized(this) {
                return mapOf(
                    "blocked" to customBlocked.toList(),
                    "allowed" to customAllowed.toList(),
                    "upstreamDns" to upstreamDnsIp,
                    "builtInCount" to builtInBlockList.size
                )
            }
        }

        fun getRecentLogsList(): List<Map<String, Any>> {
            return recentLogs.toList()
        }

        fun clearLogs() {
            recentLogs.clear()
        }

        private fun recordLog(domain: String, blocked: Boolean, category: String) {
            val now = System.currentTimeMillis()
            recentLogs.addFirst(
                mapOf(
                    "id" to "${domain}_$now",
                    "domain" to domain,
                    "blocked" to blocked,
                    "category" to category,
                    "timestamp" to now
                )
            )
            while (recentLogs.size > 40) {
                recentLogs.pollLast()
            }
        }
    }

    override fun onCreate() {
        super.onCreate()
        instance = this
        loadPrefs(this)
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        if (intent?.action == "STOP") {
            stopVpn()
            return START_NOT_STICKY
        }
        loadPrefs(this)
        startVpn()
        return START_STICKY
    }

    private fun startVpn() {
        if (isRunning) return
        isRunning = true
        isRunningActive = true

        try {
            val builder = Builder()
                .addAddress("10.0.0.2", 32)
                .addRoute("10.0.0.1", 32)
                .addDnsServer("10.0.0.1")
                .setMtu(1500)
                .setSession("Aura Mo DNS Guard")

            try {
                builder.addDisallowedApplication(packageName)
            } catch (e: Exception) {
                Log.e("AuraVpnService", "No se pudo excluir paquete propio", e)
            }

            vpnInterface = builder.establish()
            vpnInterface?.let { pfd ->
                readExecutor.submit { processPackets(pfd) }
            } ?: run {
                stopVpn()
            }
        } catch (e: Exception) {
            Log.e("AuraVpnService", "Error iniciando VPN", e)
            stopVpn()
        }
    }

    private fun processPackets(pfd: ParcelFileDescriptor) {
        val inputStream = FileInputStream(pfd.fileDescriptor)
        val outputStream = FileOutputStream(pfd.fileDescriptor)
        val packet = ByteArray(32767)

        while (isRunning) {
            try {
                val length = inputStream.read(packet)
                if (length < 28) continue

                val version = (packet[0].toInt() ushr 4) and 0x0F
                if (version != 4) continue
                val ihl = (packet[0].toInt() and 0x0F) * 4
                if (ihl < 20 || length < ihl + 8) continue

                val protocol = packet[9].toInt() and 0xFF
                if (protocol != 17) continue

                val dstPort = ((packet[ihl + 2].toInt() and 0xFF) shl 8) or
                    (packet[ihl + 3].toInt() and 0xFF)
                if (dstPort != 53) continue

                val dnsOffset = ihl + 8
                val dnsLength = length - dnsOffset
                if (dnsLength <= 12) continue

                val copyReq = packet.copyOf(length)
                dnsExecutor.submit {
                    handleDnsPacket(copyReq, ihl, dnsOffset, dnsLength, outputStream)
                }
            } catch (e: Exception) {
                if (!isRunning) break
            }
        }
    }

    private fun handleDnsPacket(
        req: ByteArray,
        ihl: Int,
        dnsOffset: Int,
        dnsLength: Int,
        outputStream: FileOutputStream
    ) {
        val domain = parseDnsDomain(req, dnsOffset, dnsLength)
        totalQueriesCount++

        var blocked = false
        var category = "Permitido"

        if (domain != null) {
            val isAllowed = synchronized(Companion) {
                customAllowed.any { domain == it || domain.endsWith(".$it") }
            }
            if (isAllowed) {
                blocked = false
                category = "Lista Blanca"
            } else {
                val isCustomBlocked = synchronized(Companion) {
                    customBlocked.any { domain == it || domain.endsWith(".$it") }
                }
                when {
                    isCustomBlocked -> {
                        blocked = true
                        category = "Regla Personalizada"
                    }
                    builtInBlockList.any { domain == it || domain.endsWith(".$it") } -> {
                        blocked = true
                        category = "Rastreador / Ads"
                    }
                    domain.contains("phishing") || domain.contains("malware") ||
                        domain.contains("spyware") || domain.contains("cryptoloot") -> {
                        blocked = true
                        category = "Amenaza Heurística"
                    }
                    domain.endsWith(".gq") || domain.endsWith(".tk") ||
                        domain.endsWith(".cf") || domain.endsWith(".ml") -> {
                        blocked = true
                        category = "TLD Alto Riesgo"
                    }
                }
            }
            recordLog(domain, blocked, category)
        }

        val dnsReply: ByteArray? = if (blocked) {
            blockedDomainsCount++
            buildNxDomainReply(req, dnsOffset, dnsLength)
        } else {
            val upstream = InetAddress.getByName(upstreamDnsIp)
            forwardDnsQuery(req, dnsOffset, dnsLength, upstream)
        }

        if (dnsReply != null && isRunning) {
            val ipUdpReply = wrapIpv4UdpReply(req, ihl, dnsReply)
            synchronized(writeLock) {
                try {
                    outputStream.write(ipUdpReply)
                } catch (_: Exception) {}
            }
        }
    }

    private fun parseDnsDomain(buf: ByteArray, dnsStart: Int, dnsLen: Int): String? {
        var pos = dnsStart + 12
        val end = dnsStart + dnsLen
        val sb = StringBuilder()
        while (pos < end) {
            val labelLen = buf[pos].toInt() and 0xFF
            pos++
            if (labelLen == 0) break
            if (pos + labelLen > end) return null
            if (sb.isNotEmpty()) sb.append('.')
            for (i in 0 until labelLen) {
                sb.append((buf[pos + i].toInt() and 0xFF).toChar())
            }
            pos += labelLen
        }
        return if (sb.isEmpty()) null else sb.toString().lowercase()
    }

    private fun buildNxDomainReply(req: ByteArray, dnsStart: Int, dnsLen: Int): ByteArray {
        val resp = ByteArray(dnsLen)
        System.arraycopy(req, dnsStart, resp, 0, dnsLen)
        resp[2] = (0x81).toByte()
        resp[3] = (0x83).toByte()
        resp[6] = 0
        resp[7] = 0
        return resp
    }

    private fun forwardDnsQuery(
        req: ByteArray,
        dnsStart: Int,
        dnsLen: Int,
        upstream: InetAddress
    ): ByteArray? {
        var socket: DatagramSocket? = null
        return try {
            socket = DatagramSocket()
            protect(socket)
            socket.soTimeout = 2500
            val outPacket = DatagramPacket(req, dnsStart, dnsLen, upstream, 53)
            socket.send(outPacket)
            val recvBuf = ByteArray(4096)
            val inPacket = DatagramPacket(recvBuf, recvBuf.size)
            socket.receive(inPacket)
            recvBuf.copyOf(inPacket.length)
        } catch (_: Exception) {
            null
        } finally {
            try {
                socket?.close()
            } catch (_: Exception) {}
        }
    }

    private fun wrapIpv4UdpReply(req: ByteArray, reqIhl: Int, dnsPayload: ByteArray): ByteArray {
        val ihl = 20
        val udpLen = 8 + dnsPayload.size
        val totalLen = ihl + udpLen
        val out = ByteArray(totalLen)

        out[0] = 0x45.toByte()
        out[1] = 0
        out[2] = ((totalLen ushr 8) and 0xFF).toByte()
        out[3] = (totalLen and 0xFF).toByte()
        out[4] = 0
        out[5] = 1
        out[6] = 0x40.toByte()
        out[7] = 0
        out[8] = 64
        out[9] = 17

        System.arraycopy(req, 16, out, 12, 4)
        System.arraycopy(req, 12, out, 16, 4)

        var sum = 0
        for (i in 0 until 20 step 2) {
            sum += ((out[i].toInt() and 0xFF) shl 8) or (out[i + 1].toInt() and 0xFF)
        }
        while ((sum ushr 16) != 0) {
            sum = (sum and 0xFFFF) + (sum ushr 16)
        }
        val checksum = sum.inv() and 0xFFFF
        out[10] = ((checksum ushr 8) and 0xFF).toByte()
        out[11] = (checksum and 0xFF).toByte()

        out[20] = req[reqIhl + 2]
        out[21] = req[reqIhl + 3]
        out[22] = req[reqIhl]
        out[23] = req[reqIhl + 1]
        out[24] = ((udpLen ushr 8) and 0xFF).toByte()
        out[25] = (udpLen and 0xFF).toByte()
        out[26] = 0
        out[27] = 0

        System.arraycopy(dnsPayload, 0, out, 28, dnsPayload.size)
        return out
    }

    private fun stopVpn() {
        isRunning = false
        isRunningActive = false
        try {
            vpnInterface?.close()
            vpnInterface = null
        } catch (e: Exception) {
            Log.e("AuraVpnService", "Error cerrando interfaz VPN", e)
        }
        stopSelf()
    }

    override fun onDestroy() {
        stopVpn()
        instance = null
        super.onDestroy()
    }
}
