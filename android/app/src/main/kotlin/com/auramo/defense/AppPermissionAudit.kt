package com.auramo.defense

/**
 * Distinguishes granted vs merely declared sensitive permissions and
 * scores risk from the granted set more heavily than declarations.
 */
object AppPermissionAudit {
    val sensitivePermissions = listOf(
        "android.permission.CAMERA",
        "android.permission.RECORD_AUDIO",
        "android.permission.ACCESS_FINE_LOCATION",
        "android.permission.ACCESS_BACKGROUND_LOCATION",
        "android.permission.READ_SMS",
        "android.permission.RECEIVE_SMS",
        "android.permission.SEND_SMS",
        "android.permission.READ_CONTACTS",
        "android.permission.READ_CALL_LOG",
        "android.permission.REQUEST_INSTALL_PACKAGES",
        "android.permission.SYSTEM_ALERT_WINDOW",
        "android.permission.BIND_ACCESSIBILITY_SERVICE",
        "android.permission.MANAGE_EXTERNAL_STORAGE",
        "android.permission.READ_EXTERNAL_STORAGE"
    )

    data class PermissionState(
        val name: String,
        val granted: Boolean,
        val grantKnown: Boolean
    )

    fun classify(
        requested: Array<String>?,
        flags: IntArray?,
        grantedFlag: Int
    ): List<PermissionState> {
        if (requested == null) return emptyList()
        val out = mutableListOf<PermissionState>()
        for (i in requested.indices) {
            val name = requested[i]
            if (!sensitivePermissions.contains(name)) continue
            val flagArray = flags
            val grantKnown = flagArray != null && i < flagArray.size
            val granted = if (flagArray != null && i < flagArray.size) {
                (flagArray[i] and grantedFlag) != 0
            } else {
                false
            }
            out.add(PermissionState(name = name, granted = granted, grantKnown = grantKnown))
        }
        return out
    }

    fun calculateRiskScore(
        permissions: List<PermissionState>,
        isSideloaded: Boolean,
        hasAccessibility: Boolean,
        isDeviceAdmin: Boolean,
        targetSdk: Int
    ): Int {
        var score = 5
        if (isSideloaded) score += 25
        if (hasAccessibility) score += 30
        if (isDeviceAdmin) score += 20
        if (targetSdk < 29) score += 15

        fun weight(name: String, grantedWeight: Int, declaredWeight: Int): Int {
            val match = permissions.filter { it.name == name }
            if (match.isEmpty()) return 0
            return if (match.any { it.granted }) grantedWeight else declaredWeight
        }

        score += weight("android.permission.REQUEST_INSTALL_PACKAGES", 15, 6)
        score += weight("android.permission.SYSTEM_ALERT_WINDOW", 15, 6)
        val smsGranted = permissions.any {
            (it.name == "android.permission.READ_SMS" || it.name == "android.permission.RECEIVE_SMS") && it.granted
        }
        val smsDeclared = permissions.any {
            it.name == "android.permission.READ_SMS" || it.name == "android.permission.RECEIVE_SMS"
        }
        if (smsGranted) score += 15 else if (smsDeclared) score += 6
        score += weight("android.permission.RECORD_AUDIO", 10, 4)
        score += weight("android.permission.CAMERA", 10, 4)
        score += weight("android.permission.ACCESS_BACKGROUND_LOCATION", 15, 6)
        return score.coerceAtMost(100)
    }

    fun buildRiskReasons(
        permissions: List<PermissionState>,
        isSideloaded: Boolean,
        hasAccessibility: Boolean,
        isDeviceAdmin: Boolean,
        targetSdk: Int
    ): List<String> {
        val reasons = mutableListOf<String>()
        if (isSideloaded) reasons.add("Instalada fuera de tiendas verificadas (+25)")
        if (hasAccessibility) reasons.add("Servicio de Accesibilidad activo (+30)")
        if (isDeviceAdmin) reasons.add("Privilegios de Administrador de dispositivo (+20)")
        if (targetSdk < 29) reasons.add("Target SDK antiguo API $targetSdk (+15)")

        fun add(name: String, grantedText: String, declaredText: String) {
            val match = permissions.filter { it.name == name }
            if (match.isEmpty()) return
            if (match.any { it.granted }) reasons.add(grantedText) else reasons.add(declaredText)
        }

        add(
            "android.permission.REQUEST_INSTALL_PACKAGES",
            "Puede instalar otros APK — permiso concedido (+15)",
            "Declara instalación de otros APK, aún no concedido (+6)"
        )
        add(
            "android.permission.SYSTEM_ALERT_WINDOW",
            "Superposición de pantalla concedida (+15)",
            "Declara superposición de pantalla, aún no concedida (+6)"
        )
        val sms = permissions.filter {
            it.name == "android.permission.READ_SMS" || it.name == "android.permission.RECEIVE_SMS"
        }
        if (sms.isNotEmpty()) {
            if (sms.any { it.granted }) {
                reasons.add("Lectura de SMS / códigos OTP concedida (+15)")
            } else {
                reasons.add("Declara lectura de SMS / OTP, aún no concedida (+6)")
            }
        }
        add(
            "android.permission.ACCESS_BACKGROUND_LOCATION",
            "Ubicación en segundo plano concedida (+15)",
            "Declara ubicación en segundo plano, aún no concedida (+6)"
        )
        return reasons
    }
}
