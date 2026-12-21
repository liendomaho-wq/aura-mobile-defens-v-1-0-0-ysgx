package com.auramo.defense

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.content.pm.ServiceInfo
import android.net.VpnService
import android.os.Build
import android.os.ParcelFileDescriptor
import android.util.Log
import java.io.FileInputStream
import java.io.FileOutputStream
import java.util.concurrent.ConcurrentLinkedDeque
import java.util.concurrent.CountDownLatch
import java.util.concurrent.Executors
import java.util.concurrent.TimeUnit
import java.util.concurrent.atomic.AtomicBoolean

class AuraVpnService : VpnService() {
    private var vpnInterface: ParcelFileDescriptor? = null
    private var outputStream: FileOutputStream? = null
    @Volatile
    private var isRunning = false
    private val readExecutor = Executors.newSingleThreadExecutor()
    private val dnsExecutor = Executors.newFixedThreadPool(4)
    private val writeLock = Any()
    private var packetEngine: VpnPacketEngine? = null

    companion object {
        private const val TAG = "AuraVpnService"
        private const val PREFS_NAME = "aura_mo_prefs"
        private const val KEY_BLOCKED = "custom_blocked_domains"
        private const val KEY_ALLOWED = "custom_allowed_domains"
        private const val KEY_UPSTREAM = "upstream_dns"
        private const val CHANNEL_ID = "aura_mo_dns_filter"
        private const val NOTIFICATION_ID = 5301
        const val ACTION_STOP = "com.auramo.defense.STOP_VPN"
        const val DNS_IPV4 = "10.0.0.1"
        const val DNS_IPV6 = "fd00:6175:7261::1"

        @Volatile
        var isRunningActive = false
            private set

        @Volatile
        var lastStartError: String? = null
            private set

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
        val builtInBlockList: Set<String> = DnsFilter.builtInBlockList

        private val startLatchLock = Any()
        private var startLatch: CountDownLatch? = null
        private val startFailed = AtomicBoolean(false)

        fun isTunnelEstablished(): Boolean {
            val svc = instance
            return isRunningActive && svc?.vpnInterface != null && svc.isRunning
        }

        fun startAndWait(context: Context, timeoutMs: Long = 8000): Boolean {
            lastStartError = null
            startFailed.set(false)
            val latch = CountDownLatch(1)
            synchronized(startLatchLock) {
                startLatch = latch
            }
            val intent = Intent(context, AuraVpnService::class.java)
            try {
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                    context.startForegroundService(intent)
                } else {
                    context.startService(intent)
                }
            } catch (e: Exception) {
                lastStartError = e.localizedMessage ?: "No se pudo iniciar el servicio VPN"
                return false
            }
            return try {
                latch.await(timeoutMs, TimeUnit.MILLISECONDS)
                isTunnelEstablished()
            } catch (_: InterruptedException) {
                isTunnelEstablished()
            }
        }

        fun requestStop(context: Context) {
            val intent = Intent(context, AuraVpnService::class.java).apply {
                action = ACTION_STOP
            }
            try {
                context.startService(intent)
            } catch (_: Exception) {
                instance?.stopVpn()
            }
        }

        private fun signalStartFinished() {
            synchronized(startLatchLock) {
                startLatch?.countDown()
                startLatch = null
            }
        }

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
                    "available" to true,
                    "blocked" to customBlocked.toList(),
                    "allowed" to customAllowed.toList(),
                    "upstreamDns" to upstreamDnsIp,
                    "builtInCount" to builtInBlockList.size,
                    "tunnelEstablished" to isTunnelEstablished()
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
        createNotificationChannel()
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        if (intent?.action == ACTION_STOP || intent?.action == "STOP") {
            stopVpn()
            return START_NOT_STICKY
        }
        loadPrefs(this)
        startAsForeground()
        startVpn()
        return START_STICKY
    }

    private fun startAsForeground() {
        val launch = packageManager.getLaunchIntentForPackage(packageName)
        val pending = PendingIntent.getActivity(
            this,
            0,
            launch,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )
        val notification = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            Notification.Builder(this, CHANNEL_ID)
        } else {
            @Suppress("DEPRECATION")
            Notification.Builder(this)
        }
            .setContentTitle("Aura Mo")
            .setContentText("Filtro DNS local activo")
            .setSmallIcon(R.mipmap.ic_launcher)
            .setOngoing(true)
            .setContentIntent(pending)
            .setCategory(Notification.CATEGORY_SERVICE)
            .build()

        if (Build.VERSION.SDK_INT >= 34) {
            startForeground(
                NOTIFICATION_ID,
                notification,
                ServiceInfo.FOREGROUND_SERVICE_TYPE_SPECIAL_USE
            )
        } else {
            startForeground(NOTIFICATION_ID, notification)
        }
    }

    private fun createNotificationChannel() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val manager = getSystemService(NotificationManager::class.java)
            val channel = NotificationChannel(
                CHANNEL_ID,
                "Filtro DNS Aura Mo",
                NotificationManager.IMPORTANCE_LOW
            ).apply {
                description = "Notificación persistente del cortafuegos DNS local"
                setShowBadge(false)
            }
            manager.createNotificationChannel(channel)
        }
    }

    private fun startVpn() {
        if (isTunnelEstablished()) {
            signalStartFinished()
            return
        }
        isRunningActive = false
        lastStartError = null

        try {
            val builder = Builder()
                .addAddress("10.0.0.2", 32)
                .addRoute(DNS_IPV4, 32)
                .addDnsServer(DNS_IPV4)
                .addAddress("fd00:6175:7261::2", 128)
                .addRoute(DNS_IPV6, 128)
                .addDnsServer(DNS_IPV6)
                .setMtu(1500)
                .setSession("Aura Mo DNS Guard")
                .setBlocking(true)

            try {
                builder.addDisallowedApplication(packageName)
            } catch (e: Exception) {
                Log.e(TAG, "No se pudo excluir paquete propio", e)
            }

            vpnInterface = builder.establish()
            val pfd = vpnInterface
            if (pfd == null) {
                lastStartError = "Android no estableció la interfaz TUN"
                startFailed.set(true)
                stopVpn()
                return
            }

            outputStream = FileOutputStream(pfd.fileDescriptor)
            packetEngine = VpnPacketEngine(
                vpn = this,
                dnsExecutor = dnsExecutor,
                writeLock = writeLock,
                outputProvider = { outputStream },
                isActive = { isRunning && isRunningActive },
                onQuery = { domain, blocked, category ->
                    totalQueriesCount++
                    if (blocked) blockedDomainsCount++
                    if (!domain.isNullOrBlank()) {
                        recordLog(domain, blocked, category)
                    }
                },
                decide = { domain ->
                    synchronized(Companion) {
                        DnsFilter.decide(domain, customAllowed, customBlocked)
                    }
                },
                upstreamIp = { upstreamDnsIp }
            )
            isRunning = true
            isRunningActive = true
            lastStartError = null
            readExecutor.submit { processPackets(pfd) }
            signalStartFinished()
        } catch (e: Exception) {
            Log.e(TAG, "Error iniciando VPN", e)
            lastStartError = e.localizedMessage ?: "Error iniciando VPN"
            startFailed.set(true)
            stopVpn()
        }
    }

    private fun processPackets(pfd: ParcelFileDescriptor) {
        val inputStream = FileInputStream(pfd.fileDescriptor)
        val packet = ByteArray(32767)
        val engine = packetEngine ?: return

        while (isRunning) {
            try {
                val length = inputStream.read(packet)
                if (length <= 0) {
                    if (!isRunning) break
                    continue
                }
                engine.handlePacket(packet, length)
            } catch (e: Exception) {
                if (!isRunning) break
                Log.w(TAG, "Lectura TUN interrumpida", e)
            }
        }
    }

    private fun stopVpn() {
        isRunning = false
        isRunningActive = false
        try {
            outputStream?.close()
        } catch (_: Exception) {
        }
        outputStream = null
        try {
            vpnInterface?.close()
        } catch (e: Exception) {
            Log.e(TAG, "Error cerrando interfaz VPN", e)
        }
        vpnInterface = null
        packetEngine = null
        try {
            stopForeground(STOP_FOREGROUND_REMOVE)
        } catch (_: Exception) {
        }
        signalStartFinished()
        stopSelf()
    }

    override fun onDestroy() {
        stopVpn()
        instance = null
        super.onDestroy()
    }

    override fun onRevoke() {
        stopVpn()
        super.onRevoke()
    }
}
