package com.auramo.defense

/**
 * Maps Android Wi-Fi security signals to honest labels.
 * Never invents WPA2/WPA3 protection when the type is unknown.
 */
object WifiSecurityParser {
    const val SECURITY_TYPE_OPEN = 0
    const val SECURITY_TYPE_WEP = 1
    const val SECURITY_TYPE_PSK = 2
    const val SECURITY_TYPE_EAP = 3
    const val SECURITY_TYPE_SAE = 4
    const val SECURITY_TYPE_OWE = 5
    const val SECURITY_TYPE_WAPI_PSK = 6
    const val SECURITY_TYPE_WAPI_CERT = 7
    const val SECURITY_TYPE_EAP_WPA3_ENTERPRISE = 8
    const val SECURITY_TYPE_EAP_WPA3_ENTERPRISE_192_BIT = 9
    const val SECURITY_TYPE_PASSPOINT_R1_R2 = 10
    const val SECURITY_TYPE_PASSPOINT_R3 = 11
    const val SECURITY_TYPE_DPP = 12
    const val SECURITY_TYPE_UNKNOWN = -1

    fun fromAndroidSecurityType(type: Int?): String {
        return when (type) {
            SECURITY_TYPE_OPEN -> "Abierta"
            SECURITY_TYPE_WEP -> "WEP"
            SECURITY_TYPE_PSK -> "WPA2"
            SECURITY_TYPE_SAE -> "WPA3"
            SECURITY_TYPE_EAP,
            SECURITY_TYPE_EAP_WPA3_ENTERPRISE,
            SECURITY_TYPE_EAP_WPA3_ENTERPRISE_192_BIT -> "WPA2/WPA3-Enterprise"
            SECURITY_TYPE_OWE -> "OWE"
            SECURITY_TYPE_DPP -> "WPA3"
            else -> "Desconocido"
        }
    }

    fun fromCapabilities(capabilities: String?): String {
        val caps = capabilities?.uppercase() ?: return "Desconocido"
        if (caps.isBlank()) return "Desconocido"
        val hasSae = caps.contains("SAE") || caps.contains("WPA3")
        val hasPsk = caps.contains("WPA2") || caps.contains("RSN") || caps.contains("WPA-PSK") ||
            caps.contains("WPA_PSK") || (caps.contains("WPA") && !hasSae)
        val hasWep = caps.contains("WEP")
        val hasEap = caps.contains("EAP")
        return when {
            hasSae && hasPsk -> "WPA2/WPA3"
            hasSae -> "WPA3"
            hasEap && hasPsk -> "WPA2-Enterprise"
            hasPsk -> "WPA2"
            hasWep -> "WEP"
            caps.contains("ESS") && !hasSae && !hasPsk && !hasWep && !hasEap -> "Abierta"
            caps.contains("OWE") -> "OWE"
            else -> "Desconocido"
        }
    }

    fun resolve(securityType: Int?, capabilities: String?): String {
        val fromType = fromAndroidSecurityType(securityType)
        if (fromType != "Desconocido") return fromType
        return fromCapabilities(capabilities)
    }
}
