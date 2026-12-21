package com.auramo.defense

/**
 * Pure DNS / blocklist helpers shared by the VPN packet path.
 * Dummy RFC 2606 names are intentionally absent from the default list.
 */
object DnsFilter {
    const val RCODE_NOERROR = 0
    const val RCODE_SERVFAIL = 2
    const val RCODE_NXDOMAIN = 3

    val builtInBlockList: Set<String> = setOf(
        "ads.malware-domain.org",
        "telemetry.badapp.io",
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

    data class Decision(
        val blocked: Boolean,
        val category: String
    )

    fun matchesDomain(domain: String, rule: String): Boolean {
        val host = domain.trim().lowercase().trimEnd('.')
        val needle = rule.trim().lowercase().trimEnd('.')
        if (host.isEmpty() || needle.isEmpty()) return false
        return host == needle || host.endsWith(".$needle")
    }

    fun decide(
        domain: String?,
        customAllowed: Collection<String>,
        customBlocked: Collection<String>,
        builtIn: Set<String> = builtInBlockList
    ): Decision {
        if (domain.isNullOrBlank()) {
            return Decision(blocked = false, category = "Permitido")
        }
        val host = domain.trim().lowercase().trimEnd('.')
        if (customAllowed.any { matchesDomain(host, it) }) {
            return Decision(blocked = false, category = "Lista Blanca")
        }
        if (customBlocked.any { matchesDomain(host, it) }) {
            return Decision(blocked = true, category = "Regla Personalizada")
        }
        if (builtIn.any { matchesDomain(host, it) }) {
            return Decision(blocked = true, category = "Rastreador / Ads")
        }
        if (host.contains("phishing") || host.contains("malware") ||
            host.contains("spyware") || host.contains("cryptoloot")
        ) {
            return Decision(blocked = true, category = "Amenaza Heurística")
        }
        if (host.endsWith(".gq") || host.endsWith(".tk") ||
            host.endsWith(".cf") || host.endsWith(".ml")
        ) {
            return Decision(blocked = true, category = "TLD Alto Riesgo")
        }
        return Decision(blocked = false, category = "Permitido")
    }

    fun parseDomain(buf: ByteArray, dnsStart: Int, dnsLen: Int): String? {
        if (dnsLen < 12 || dnsStart < 0 || dnsStart + dnsLen > buf.size) return null
        var pos = dnsStart + 12
        val end = dnsStart + dnsLen
        val sb = StringBuilder()
        var jumps = 0
        while (pos < end) {
            val labelLen = buf[pos].toInt() and 0xFF
            if (labelLen == 0) break
            if (labelLen and 0xC0 == 0xC0) {
                if (pos + 1 >= end) return null
                val pointer = ((labelLen and 0x3F) shl 8) or (buf[pos + 1].toInt() and 0xFF)
                if (pointer < dnsStart || pointer >= end || jumps++ > 10) return null
                pos = pointer
                continue
            }
            pos++
            if (labelLen > 63 || pos + labelLen > end) return null
            if (sb.isNotEmpty()) sb.append('.')
            for (i in 0 until labelLen) {
                sb.append((buf[pos + i].toInt() and 0xFF).toChar())
            }
            pos += labelLen
        }
        return if (sb.isEmpty()) null else sb.toString().lowercase()
    }

    fun buildStatusReply(query: ByteArray, rcode: Int): ByteArray {
        val len = query.size.coerceAtLeast(12)
        val resp = ByteArray(len)
        System.arraycopy(query, 0, resp, 0, query.size.coerceAtMost(len))
        val rd = query[2].toInt() and 0x01
        resp[2] = (0x80 or rd).toByte()
        resp[3] = (0x80 or (rcode and 0x0F)).toByte()
        resp[6] = 0
        resp[7] = 0
        resp[8] = 0
        resp[9] = 0
        resp[10] = 0
        resp[11] = 0
        return resp
    }

    fun truncateUdpIfNeeded(reply: ByteArray, maxPayload: Int): ByteArray {
        if (reply.size <= maxPayload) return reply
        val truncatedSize = maxPayload.coerceAtLeast(12).coerceAtMost(reply.size)
        val out = reply.copyOf(truncatedSize)
        out[2] = (out[2].toInt() or 0x02).toByte()
        return out
    }

    fun isTruncated(reply: ByteArray): Boolean {
        return reply.size >= 3 && (reply[2].toInt() and 0x02) != 0
    }
}
