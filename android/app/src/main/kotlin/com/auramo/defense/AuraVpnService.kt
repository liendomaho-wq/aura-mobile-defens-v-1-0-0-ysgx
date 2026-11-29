package com.auramo.defense

import android.content.Intent
import android.net.VpnService
import android.os.ParcelFileDescriptor
import android.util.Log
import java.io.FileInputStream
import java.io.FileOutputStream
import java.net.DatagramPacket
import java.net.DatagramSocket
import java.net.InetAddress
import java.util.concurrent.Executors

class AuraVpnService : VpnService() {
    private var vpnInterface: ParcelFileDescriptor? = null
    @Volatile
    private var isRunning = false
    private val executorService = Executors.newSingleThreadExecutor()

    companion object {
        @Volatile
        var isRunningActive = false
        var instance: AuraVpnService? = null
        @Volatile
        var blockedDomainsCount = 0L
        @Volatile
        var totalQueriesCount = 0L

        val blockList = setOf(
            "tracking.example.com",
            "ads.malware-domain.org",
            "telemetry.badapp.io",
            "phishing.test.net"
        )
    }

    override fun onCreate() {
        super.onCreate()
        instance = this
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        if (intent?.action == "STOP") {
            stopVpn()
            return START_NOT_STICKY
        }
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
                executorService.submit { processPackets(pfd) }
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
        val upstreamDns = InetAddress.getByName("1.1.1.1")

        while (isRunning) {
            try {
                val length = inputStream.read(packet)
                if (length <= 0) continue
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

                val domain = parseDnsDomain(packet, dnsOffset, dnsLength)
                totalQueriesCount++

                val blocked = domain != null && (
                    blockList.any { domain == it || domain.endsWith(".$it") } ||
                        domain.contains("phishing") ||
                        domain.contains("malware")
                )

                val dnsReply: ByteArray? = if (blocked) {
                    blockedDomainsCount++
                    buildNxDomainReply(packet, dnsOffset, dnsLength)
                } else {
                    forwardDnsQuery(packet, dnsOffset, dnsLength, upstreamDns)
                }

                if (dnsReply != null) {
                    val ipUdpReply = wrapIpv4UdpReply(packet, ihl, dnsReply)
                    outputStream.write(ipUdpReply)
                }
            } catch (e: Exception) {
                if (!isRunning) break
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
        return try {
            val socket = DatagramSocket()
            protect(socket)
            socket.soTimeout = 2500
            val outPacket = DatagramPacket(req, dnsStart, dnsLen, upstream, 53)
            socket.send(outPacket)
            val recvBuf = ByteArray(4096)
            val inPacket = DatagramPacket(recvBuf, recvBuf.size)
            socket.receive(inPacket)
            socket.close()
            recvBuf.copyOf(inPacket.length)
        } catch (_: Exception) {
            null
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

        // Swap source and destination IPs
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

        // Swap source and destination UDP ports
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
