package com.auramo/defense

import android.content.Intent
import android.net.VpnService
import android.os.ParcelFileDescriptor
import android.util.Log
import java.io.FileInputStream
import java.io.FileOutputStream
import java.nio.ByteBuffer
import java.util.concurrent.ConcurrentHashMap
import java.util.concurrent.atomic.AtomicBoolean

class AuraVpnService : VpnService(), Runnable {
    companion me {
        const val ACTION_START = "com.auramo.defense.START_VPN"
        const val ACTION_STOP = "com.auramo.defense.STOP_VPN"
        @Volatile var isRunning = false
        val blockedDomainsCount = java.util.concurrent.atomic.AtomicLong(0)
        val totalQueriesCount = java.util.concurrent.atomic.AtomicLong(0)
        var onLogCallback: ((String) -> Unit)? = null
    }

    private var vpnInterface: ParcelFileDescriptor? = null
    private var vpnThread: Thread? = null
    private val isServiceRunning = AtomicBoolean(false)

    private val blocklist = setOf(
        "tracker.ads.com",
        "telemetry.malware-domain.com",
        "analytics.tracking.net",
        "phishing.test.org",
        "bad-actor.adserver.io"
    )

    override onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        val action = intent?.action
        if (action == ACTION_STOP) {
            stopVpn()
            return START_NOT_STICKY
        }
        if (action == ACTION_START || isRunning.not()) {
            startVpn()
        }
        return START_STICKY
    }

    private fun startVpn() {
        if (isServiceRunning.get()) return
        try {
            val builder = Builder()
                .setSession("AuraGuardLocal")
                .addAddress("10.0.0.2", 32)
                .addDnsServer("1.1.1.1")
                .addDnsServer("8.8.8.8")
                .addRoute("0.0.0.0", 0)
            
            vpnInterface = builder.establish()
            isServiceRunning.set(true)
            isRunning = true
            vpnThread = Thread(this, "AuraVpnThread").apply { start() }
            logToBridge("AURA Local Firewall & DNS Guard Activo (Sin Root)")
        } catch (e: Exception) {
            Log.e("AuraVpnService", "Error al iniciar VPN", e)
            stopVpn()
        }
    }

    private fun stopVpn() {
        isServiceRunning.set(false)
        isRunning = false
        try {
            vpnInterface?.close()
            vpnInterface = null
        } catch (e: Exception) {
            Log.e("AuraVpnService", "Error cerrando interface", e)
        }
        vpnThread?.interrupt()
        vpnThread = null
        stopSelf()
        logToBridge("Cortafuegos AURA Desactivado")
    }

    override fun run() {
        try {
            val input = FileInputStream(vpnInterface?.fileDescriptor)
            val output = FileOutputStream(vpnInterface?.fileDescriptor)
            val buffer = ByteBuffer.allocate(32767)

            while (isServiceRunning.get()) {
                val length = input.read(buffer.array())
                if (length > 0) {
                    totalQueriesCount.incrementAndGet()
                    val packetData = String(buffer.array(), 0, length, Charsets.ISO_8859_1)
                    
                    var blocked = false
                    for (domain in blocklist) {
                        if (packetData.contains(domain)) {
                            blocked = true
                            blockedDomainsCount.incrementAndGet()
                            logToBridge("BLOQUEADO DNS: $domain")
                            break
                        }
                    }
                    
                    if (!blocked) {
                        output.write(buffer.array(), 0, length)
                    }
                    buffer.clear()
                }
                Thread.sleep(10)
            }
        } catch (e: Exception) {
            Log.d("AuraVpnService", "Loop finalizado o interrumpido")
        } finally {
            stopVpn()
        }
    }

    private fun logToBridge(msg: String) {
        onLogCallback?.invoke(msg)
    }

    override fun onDestroy() {
        stopVpn()
        super.onDestroy()
    }
}