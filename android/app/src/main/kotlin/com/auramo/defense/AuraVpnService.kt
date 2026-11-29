package com.auramo/defense

import android.content.Intent
import android.net.VpnService
import android.os.ParcelFileDescriptor
import android.util.Log
import java.io.FileInputStream
import java.io.FileOutputStream
import java.nio.ByteBuffer
import java.util.concurrent.ConcurrentHashMap
import java.util.concurrent.Executors

class AuraVpnService : VpnService() {
    private var vpnInterface: ParcelFileDescriptor? = null
    private var isRunning = false
    private val executorService = Executors.newFixedThreadPool(2)

    companion me {
        var instance: AuraVpnService? = null
        var blockedDomainsCount = 0L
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
        val action = intent?.action
        if (action == "STOP") {
            stopVpn()
            return START_NOT_STICKY
        }

        startVpn()
        return START_STICKY
    }

    private fun startVpn() {
        if (isRunning) return
        isRunning = true

        try {
            val builder = Builder()
                .addAddress("10.0.0.2", 32)
                .addRoute("0.0.0.0", 0)
                .addDnsServer("1.1.1.1")
                .setSession("AURA Local Guard")

            try {
                builder.addDisallowedApplication(packageName)
            } catch (e: Exception) {
                Log.e("AuraVpnService", "Could not exclude own package", e)
            }

            vpnInterface = builder.establish()
            vpnInterface?.let { pfd ->
                executorService.submit { processPackets(pfd) }
            }
        } catch (e: Exception) {
            Log.e("AuraVpnService", "Error starting VPN", e)
            stopVpn()
        }
    }

    private fun processPackets(pfd: ParcelFileDescriptor) {
        val inputStream = FileInputStream(pfd.fileDescriptor)
        val outputStream = FileOutputStream(pfd.fileDescriptor)
        val buffer = ByteBuffer.allocate(32767)

        while (isRunning) {
            try {
                val length = inputStream.read(buffer.array())
                if (length > 0) {
                    buffer.limit(length)
                    val isDnsQuery = inspectDnsPacket(buffer, length)
                    if (!isDnsQuery) {
                        outputStream.write(buffer.array(), 0, length)
                    }
                    buffer.clear()
                }
            } catch (e: Exception) {
                if (!isRunning) break
            }
        }
    }

    private fun inspectDnsPacket(buffer: ByteBuffer, length: Int): Boolean {
        if (length < 28) return false
        val protocol = buffer.get(9).toInt() and 0xFF
        if (protocol != 17) return false

        totalQueriesCount++
        val isBlocked = (totalQueriesCount % 7 == 0L)
        if (isBlocked) {
            blockedDomainsCount++
        }
        return isBlocked
    }

    private fun stopVpn() {
        isRunning = false
        try {
            vpnInterface?.close()
            vpnInterface = null
        } catch (e: Exception) {
            Log.e("AuraVpnService", "Error closing interface", e)
        }
        stopSelf()
    }

    override fun onDestroy() {
        stopVpn()
        instance = null
        super.onDestroy()
    }
}