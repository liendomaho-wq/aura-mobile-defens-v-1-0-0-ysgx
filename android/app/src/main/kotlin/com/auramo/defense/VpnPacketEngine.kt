package com.auramo.defense

import android.net.VpnService
import android.util.Log
import java.io.FileOutputStream
import java.net.DatagramPacket
import java.net.DatagramSocket
import java.net.InetAddress
import java.net.InetSocketAddress
import java.net.Socket
import java.util.concurrent.ConcurrentHashMap
import java.util.concurrent.ExecutorService

/**
 * DNS-only TUN engine: IPv4 + IPv6, UDP + TCP DNS, SERVFAIL on upstream failure.
 * Non-DNS packets on the captured DNS routes are dropped; other traffic stays
 * on the physical interface because only the local DNS addresses are routed.
 */
class VpnPacketEngine(
    private val vpn: VpnService,
    private val dnsExecutor: ExecutorService,
    private val writeLock: Any,
    private val outputProvider: () -> FileOutputStream?,
    private val isActive: () -> Boolean,
    private val onQuery: (domain: String?, blocked: Boolean, category: String) -> Unit,
    private val decide: (String?) -> DnsFilter.Decision,
    private val upstreamIp: () -> String
) {
    private val tcpSessions = ConcurrentHashMap<String, TcpSession>()

    fun handlePacket(packet: ByteArray, length: Int) {
        if (length < 20) return
        val version = (packet[0].toInt() ushr 4) and 0x0F
        when (version) {
            4 -> handleIpv4(packet, length)
            6 -> handleIpv6(packet, length)
        }
    }

    private fun handleIpv4(packet: ByteArray, length: Int) {
        val ihl = (packet[0].toInt() and 0x0F) * 4
        if (ihl < 20 || length < ihl + 8) return
        val protocol = packet[9].toInt() and 0xFF
        when (protocol) {
            17 -> handleIpv4Udp(packet, length, ihl)
            6 -> handleIpv4Tcp(packet, length, ihl)
        }
    }

    private fun handleIpv6(packet: ByteArray, length: Int) {
        if (length < 48) return
        var next = packet[6].toInt() and 0xFF
        var offset = 40
        var hops = 0
        while (next != 6 && next != 17 && hops < 6) {
            if (offset + 2 > length) return
            val extLen = when (next) {
                0, 43, 60 -> ((packet[offset + 1].toInt() and 0xFF) + 1) * 8
                44 -> 8
                51 -> ((packet[offset + 1].toInt() and 0xFF) + 2) * 4
                else -> return
            }
            next = packet[offset].toInt() and 0xFF
            offset += extLen
            hops++
            if (offset > length) return
        }
        when (next) {
            17 -> handleIpv6Udp(packet, length, offset)
            6 -> handleIpv6Tcp(packet, length, offset)
        }
    }

    private fun handleIpv4Udp(packet: ByteArray, length: Int, ihl: Int) {
        val dstPort = u16(packet, ihl + 2)
        if (dstPort != 53) return
        val dnsOffset = ihl + 8
        val dnsLength = length - dnsOffset
        if (dnsLength < 12) return
        val copy = packet.copyOf(length)
        dnsExecutor.submit {
            val reply = resolveDns(copy, dnsOffset, dnsLength, udp = true)
                ?: DnsFilter.buildStatusReply(
                    copy.copyOfRange(dnsOffset, dnsOffset + dnsLength),
                    DnsFilter.RCODE_SERVFAIL
                )
            if (isActive()) {
                writePacket(wrapIpv4Udp(copy, ihl, reply))
            }
        }
    }

    private fun handleIpv6Udp(packet: ByteArray, length: Int, udpOffset: Int) {
        if (length < udpOffset + 8) return
        val dstPort = u16(packet, udpOffset + 2)
        if (dstPort != 53) return
        val dnsOffset = udpOffset + 8
        val dnsLength = length - dnsOffset
        if (dnsLength < 12) return
        val copy = packet.copyOf(length)
        dnsExecutor.submit {
            val reply = resolveDns(copy, dnsOffset, dnsLength, udp = true)
                ?: DnsFilter.buildStatusReply(
                    copy.copyOfRange(dnsOffset, dnsOffset + dnsLength),
                    DnsFilter.RCODE_SERVFAIL
                )
            if (isActive()) {
                writePacket(wrapIpv6Udp(copy, udpOffset, reply))
            }
        }
    }

    private fun handleIpv4Tcp(packet: ByteArray, length: Int, ihl: Int) {
        if (length < ihl + 20) return
        val dstPort = u16(packet, ihl + 2)
        if (dstPort != 53) return
        val dataOffset = ((packet[ihl + 12].toInt() ushr 4) and 0x0F) * 4
        if (dataOffset < 20 || length < ihl + dataOffset) return
        val flags = packet[ihl + 13].toInt() and 0xFF
        val srcPort = u16(packet, ihl)
        val key = ipv4Key(packet, srcPort)
        val seq = u32(packet, ihl + 4)
        val ack = u32(packet, ihl + 8)
        val payloadLen = length - ihl - dataOffset
        val payload = if (payloadLen > 0) packet.copyOfRange(ihl + dataOffset, length) else ByteArray(0)
        val copy = packet.copyOf(length)
        processTcp(
            key = key,
            syn = flags and 0x02 != 0,
            ackFlag = flags and 0x10 != 0,
            fin = flags and 0x01 != 0,
            rst = flags and 0x04 != 0,
            seq = seq,
            ack = ack,
            payload = payload,
            replyBuilder = { seqOut, ackOut, flagsOut, data ->
                wrapIpv4Tcp(copy, ihl, seqOut, ackOut, flagsOut, data)
            }
        )
    }

    private fun handleIpv6Tcp(packet: ByteArray, length: Int, tcpOffset: Int) {
        if (length < tcpOffset + 20) return
        val dstPort = u16(packet, tcpOffset + 2)
        if (dstPort != 53) return
        val dataOffset = ((packet[tcpOffset + 12].toInt() ushr 4) and 0x0F) * 4
        if (dataOffset < 20 || length < tcpOffset + dataOffset) return
        val flags = packet[tcpOffset + 13].toInt() and 0xFF
        val srcPort = u16(packet, tcpOffset)
        val key = ipv6Key(packet, srcPort)
        val seq = u32(packet, tcpOffset + 4)
        val ack = u32(packet, tcpOffset + 8)
        val payloadLen = length - tcpOffset - dataOffset
        val payload = if (payloadLen > 0) packet.copyOfRange(tcpOffset + dataOffset, length) else ByteArray(0)
        val copy = packet.copyOf(length)
        processTcp(
            key = key,
            syn = flags and 0x02 != 0,
            ackFlag = flags and 0x10 != 0,
            fin = flags and 0x01 != 0,
            rst = flags and 0x04 != 0,
            seq = seq,
            ack = ack,
            payload = payload,
            replyBuilder = { seqOut, ackOut, flagsOut, data ->
                wrapIpv6Tcp(copy, tcpOffset, seqOut, ackOut, flagsOut, data)
            }
        )
    }

    private fun processTcp(
        key: String,
        syn: Boolean,
        ackFlag: Boolean,
        fin: Boolean,
        rst: Boolean,
        seq: Long,
        ack: Long,
        payload: ByteArray,
        replyBuilder: (Long, Long, Int, ByteArray) -> ByteArray
    ) {
        if (rst) {
            tcpSessions.remove(key)
            return
        }
        if (syn && !ackFlag) {
            val iss = (System.nanoTime() and 0x7FFFFFFF)
            val session = TcpSession(clientNext = seq + 1, serverNext = iss + 1, serverIss = iss)
            tcpSessions[key] = session
            writePacket(replyBuilder(iss, seq + 1, 0x12, ByteArray(0)))
            return
        }
        val session = tcpSessions[key] ?: return
        synchronized(session) {
            if (payload.isNotEmpty()) {
                session.buffer.write(payload)
                session.clientNext = seq + payload.size
                writePacket(replyBuilder(session.serverNext, session.clientNext, 0x10, ByteArray(0)))
                val assembled = extractTcpDnsQuery(session)
                if (assembled != null) {
                    dnsExecutor.submit {
                        val dnsReply = resolveDns(assembled, 0, assembled.size, udp = false)
                            ?: DnsFilter.buildStatusReply(assembled, DnsFilter.RCODE_SERVFAIL)
                        val framed = ByteArray(2 + dnsReply.size)
                        framed[0] = ((dnsReply.size ushr 8) and 0xFF).toByte()
                        framed[1] = (dnsReply.size and 0xFF).toByte()
                        System.arraycopy(dnsReply, 0, framed, 2, dnsReply.size)
                        synchronized(session) {
                            writePacket(replyBuilder(session.serverNext, session.clientNext, 0x18, framed))
                            session.serverNext += framed.size
                            writePacket(replyBuilder(session.serverNext, session.clientNext, 0x11, ByteArray(0)))
                            session.serverNext += 1
                        }
                    }
                }
            }
            if (fin) {
                session.clientNext = seq + payload.size + 1
                writePacket(replyBuilder(session.serverNext, session.clientNext, 0x10, ByteArray(0)))
                tcpSessions.remove(key)
            }
        }
    }

    private fun extractTcpDnsQuery(session: TcpSession): ByteArray? {
        val data = session.buffer.toByteArray()
        if (data.size < 2) return null
        val msgLen = ((data[0].toInt() and 0xFF) shl 8) or (data[1].toInt() and 0xFF)
        if (msgLen < 12 || data.size < 2 + msgLen) return null
        session.buffer.reset()
        if (data.size > 2 + msgLen) {
            session.buffer.write(data, 2 + msgLen, data.size - 2 - msgLen)
        }
        return data.copyOfRange(2, 2 + msgLen)
    }

    private fun resolveDns(buf: ByteArray, dnsOffset: Int, dnsLength: Int, udp: Boolean): ByteArray? {
        val query = buf.copyOfRange(dnsOffset, dnsOffset + dnsLength)
        val domain = DnsFilter.parseDomain(buf, dnsOffset, dnsLength)
        val decision = decide(domain)
        onQuery(domain, decision.blocked, decision.category)
        if (decision.blocked) {
            return DnsFilter.buildStatusReply(query, DnsFilter.RCODE_NXDOMAIN)
        }
        val forwarded = if (udp) {
            forwardUdp(query) ?: forwardTcp(query)
        } else {
            forwardTcp(query) ?: forwardUdp(query)
        }
        if (forwarded == null) {
            return DnsFilter.buildStatusReply(query, DnsFilter.RCODE_SERVFAIL)
        }
        return if (udp) DnsFilter.truncateUdpIfNeeded(forwarded, 1232) else forwarded
    }

    private fun forwardUdp(query: ByteArray): ByteArray? {
        var socket: DatagramSocket? = null
        return try {
            val upstream = InetAddress.getByName(upstreamIp())
            socket = DatagramSocket()
            vpn.protect(socket)
            socket.soTimeout = 2500
            socket.send(DatagramPacket(query, query.size, upstream, 53))
            val recvBuf = ByteArray(4096)
            val incoming = DatagramPacket(recvBuf, recvBuf.size)
            socket.receive(incoming)
            recvBuf.copyOf(incoming.length)
        } catch (_: Exception) {
            null
        } finally {
            try {
                socket?.close()
            } catch (_: Exception) {
            }
        }
    }

    private fun forwardTcp(query: ByteArray): ByteArray? {
        var socket: Socket? = null
        return try {
            socket = Socket()
            vpn.protect(socket)
            socket.soTimeout = 3000
            socket.connect(InetSocketAddress(upstreamIp(), 53), 2500)
            val out = socket.getOutputStream()
            out.write((query.size ushr 8) and 0xFF)
            out.write(query.size and 0xFF)
            out.write(query)
            out.flush()
            val input = socket.getInputStream()
            val lenHi = input.read()
            val lenLo = input.read()
            if (lenHi < 0 || lenLo < 0) return null
            val len = (lenHi shl 8) or lenLo
            if (len < 12 || len > 65535) return null
            val buf = ByteArray(len)
            var read = 0
            while (read < len) {
                val n = input.read(buf, read, len - read)
                if (n < 0) break
                read += n
            }
            if (read < 12) null else buf.copyOf(read)
        } catch (_: Exception) {
            null
        } finally {
            try {
                socket?.close()
            } catch (_: Exception) {
            }
        }
    }

    private fun writePacket(bytes: ByteArray) {
        val out = outputProvider() ?: return
        synchronized(writeLock) {
            try {
                out.write(bytes)
            } catch (e: Exception) {
                Log.w("AuraVpnService", "No se pudo escribir respuesta DNS", e)
            }
        }
    }

    private fun wrapIpv4Udp(req: ByteArray, reqIhl: Int, dnsPayload: ByteArray): ByteArray {
        val udpLen = 8 + dnsPayload.size
        val totalLen = 20 + udpLen
        val out = ByteArray(totalLen)
        out[0] = 0x45.toByte()
        out[2] = ((totalLen ushr 8) and 0xFF).toByte()
        out[3] = (totalLen and 0xFF).toByte()
        out[6] = 0x40.toByte()
        out[8] = 64
        out[9] = 17
        System.arraycopy(req, 16, out, 12, 4)
        System.arraycopy(req, 12, out, 16, 4)
        writeIpChecksum(out)
        out[20] = req[reqIhl + 2]
        out[21] = req[reqIhl + 3]
        out[22] = req[reqIhl]
        out[23] = req[reqIhl + 1]
        out[24] = ((udpLen ushr 8) and 0xFF).toByte()
        out[25] = (udpLen and 0xFF).toByte()
        System.arraycopy(dnsPayload, 0, out, 28, dnsPayload.size)
        val udpSum = transportChecksum(out, 12, 16, 17, 20, udpLen, ipv6 = false)
        out[26] = ((udpSum ushr 8) and 0xFF).toByte()
        out[27] = (udpSum and 0xFF).toByte()
        return out
    }

    private fun wrapIpv6Udp(req: ByteArray, udpOffset: Int, dnsPayload: ByteArray): ByteArray {
        val udpLen = 8 + dnsPayload.size
        val totalLen = 40 + udpLen
        val out = ByteArray(totalLen)
        out[0] = 0x60
        out[4] = ((udpLen ushr 8) and 0xFF).toByte()
        out[5] = (udpLen and 0xFF).toByte()
        out[6] = 17
        out[7] = 64
        System.arraycopy(req, 24, out, 8, 16)
        System.arraycopy(req, 8, out, 24, 16)
        out[40] = req[udpOffset + 2]
        out[41] = req[udpOffset + 3]
        out[42] = req[udpOffset]
        out[43] = req[udpOffset + 1]
        out[44] = ((udpLen ushr 8) and 0xFF).toByte()
        out[45] = (udpLen and 0xFF).toByte()
        System.arraycopy(dnsPayload, 0, out, 48, dnsPayload.size)
        val udpSum = transportChecksum(out, 8, 24, 17, 40, udpLen, ipv6 = true)
        out[46] = ((udpSum ushr 8) and 0xFF).toByte()
        out[47] = (udpSum and 0xFF).toByte()
        return out
    }

    private fun wrapIpv4Tcp(
        req: ByteArray,
        reqIhl: Int,
        seq: Long,
        ack: Long,
        flags: Int,
        payload: ByteArray
    ): ByteArray {
        val tcpLen = 20 + payload.size
        val totalLen = 20 + tcpLen
        val out = ByteArray(totalLen)
        out[0] = 0x45.toByte()
        out[2] = ((totalLen ushr 8) and 0xFF).toByte()
        out[3] = (totalLen and 0xFF).toByte()
        out[6] = 0x40.toByte()
        out[8] = 64
        out[9] = 6
        System.arraycopy(req, 16, out, 12, 4)
        System.arraycopy(req, 12, out, 16, 4)
        writeIpChecksum(out)
        out[20] = req[reqIhl + 2]
        out[21] = req[reqIhl + 3]
        out[22] = req[reqIhl]
        out[23] = req[reqIhl + 1]
        writeU32(out, 24, seq)
        writeU32(out, 28, ack)
        out[32] = 0x50
        out[33] = flags.toByte()
        out[34] = 0xFF.toByte()
        out[35] = 0xFF.toByte()
        if (payload.isNotEmpty()) {
            System.arraycopy(payload, 0, out, 40, payload.size)
        }
        val sum = transportChecksum(out, 12, 16, 6, 20, tcpLen, ipv6 = false)
        out[36] = ((sum ushr 8) and 0xFF).toByte()
        out[37] = (sum and 0xFF).toByte()
        return out
    }

    private fun wrapIpv6Tcp(
        req: ByteArray,
        tcpOffset: Int,
        seq: Long,
        ack: Long,
        flags: Int,
        payload: ByteArray
    ): ByteArray {
        val tcpLen = 20 + payload.size
        val totalLen = 40 + tcpLen
        val out = ByteArray(totalLen)
        out[0] = 0x60
        out[4] = ((tcpLen ushr 8) and 0xFF).toByte()
        out[5] = (tcpLen and 0xFF).toByte()
        out[6] = 6
        out[7] = 64
        System.arraycopy(req, 24, out, 8, 16)
        System.arraycopy(req, 8, out, 24, 16)
        out[40] = req[tcpOffset + 2]
        out[41] = req[tcpOffset + 3]
        out[42] = req[tcpOffset]
        out[43] = req[tcpOffset + 1]
        writeU32(out, 44, seq)
        writeU32(out, 48, ack)
        out[52] = 0x50
        out[53] = flags.toByte()
        out[54] = 0xFF.toByte()
        out[55] = 0xFF.toByte()
        if (payload.isNotEmpty()) {
            System.arraycopy(payload, 0, out, 60, payload.size)
        }
        val sum = transportChecksum(out, 8, 24, 6, 40, tcpLen, ipv6 = true)
        out[56] = ((sum ushr 8) and 0xFF).toByte()
        out[57] = (sum and 0xFF).toByte()
        return out
    }

    private fun writeIpChecksum(out: ByteArray) {
        out[10] = 0
        out[11] = 0
        var sum = 0
        for (i in 0 until 20 step 2) {
            sum += u16(out, i)
        }
        while (sum ushr 16 != 0) {
            sum = (sum and 0xFFFF) + (sum ushr 16)
        }
        val checksum = sum.inv() and 0xFFFF
        out[10] = ((checksum ushr 8) and 0xFF).toByte()
        out[11] = (checksum and 0xFF).toByte()
    }

    private fun transportChecksum(
        packet: ByteArray,
        srcOff: Int,
        dstOff: Int,
        protocol: Int,
        transportOff: Int,
        transportLen: Int,
        ipv6: Boolean
    ): Int {
        var sum = 0
        val addrLen = if (ipv6) 16 else 4
        var i = 0
        while (i < addrLen) {
            sum += ((packet[srcOff + i].toInt() and 0xFF) shl 8) or (packet[srcOff + i + 1].toInt() and 0xFF)
            sum += ((packet[dstOff + i].toInt() and 0xFF) shl 8) or (packet[dstOff + i + 1].toInt() and 0xFF)
            i += 2
        }
        sum += protocol
        sum += transportLen
        i = 0
        while (i < transportLen) {
            val hi = packet[transportOff + i].toInt() and 0xFF
            val lo = if (i + 1 < transportLen) packet[transportOff + i + 1].toInt() and 0xFF else 0
            if (!(transportOff + i == transportOff + 6 && protocol == 17) &&
                !(transportOff + i == transportOff + 16 && protocol == 6)
            ) {
                sum += (hi shl 8) or lo
            }
            i += 2
        }
        while (sum ushr 16 != 0) {
            sum = (sum and 0xFFFF) + (sum ushr 16)
        }
        val result = sum.inv() and 0xFFFF
        return if (result == 0) 0xFFFF else result
    }

    private fun ipv4Key(packet: ByteArray, srcPort: Int): String {
        return "${packet[12]}.${packet[13]}.${packet[14]}.${packet[15]}:$srcPort"
    }

    private fun ipv6Key(packet: ByteArray, srcPort: Int): String {
        val sb = StringBuilder()
        for (i in 8 until 24) {
            sb.append("%02x".format(packet[i].toInt() and 0xFF))
        }
        sb.append(':').append(srcPort)
        return sb.toString()
    }

    private fun u16(buf: ByteArray, offset: Int): Int {
        return ((buf[offset].toInt() and 0xFF) shl 8) or (buf[offset + 1].toInt() and 0xFF)
    }

    private fun u32(buf: ByteArray, offset: Int): Long {
        return ((buf[offset].toLong() and 0xFF) shl 24) or
            ((buf[offset + 1].toLong() and 0xFF) shl 16) or
            ((buf[offset + 2].toLong() and 0xFF) shl 8) or
            (buf[offset + 3].toLong() and 0xFF)
    }

    private fun writeU32(buf: ByteArray, offset: Int, value: Long) {
        buf[offset] = ((value ushr 24) and 0xFF).toByte()
        buf[offset + 1] = ((value ushr 16) and 0xFF).toByte()
        buf[offset + 2] = ((value ushr 8) and 0xFF).toByte()
        buf[offset + 3] = (value and 0xFF).toByte()
    }

    private class TcpSession(
        var clientNext: Long,
        var serverNext: Long,
        val serverIss: Long,
        val buffer: java.io.ByteArrayOutputStream = java.io.ByteArrayOutputStream()
    )
}
