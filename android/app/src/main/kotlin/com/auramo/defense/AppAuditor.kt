package com.auramo.defense

import android.accessibilityservice.AccessibilityServiceInfo
import android.app.admin.DevicePolicyManager
import android.content.Context
import android.content.Intent
import android.content.pm.ApplicationInfo
import android.content.pm.PackageInfo
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.provider.Settings
import android.view.accessibility.AccessibilityManager
import java.security.MessageDigest

class AppAuditor(private val context: Context) {

    @Suppress("DEPRECATION")
    fun getInstalledApps(): List<Map<String, Any>> {
        val pm = context.packageManager
        val flags = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
            PackageManager.GET_PERMISSIONS or PackageManager.GET_SIGNING_CERTIFICATES
        } else {
            PackageManager.GET_PERMISSIONS or PackageManager.GET_SIGNATURES
        }

        val installedPackages = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            pm.getInstalledPackages(PackageManager.PackageInfoFlags.of(flags.toLong()))
        } else {
            pm.getInstalledPackages(flags)
        }

        val accessibilityPackages = getActiveAccessibilityServices()
        val adminPackages = getDeviceAdminPackages()
        val appList = mutableListOf<Map<String, Any>>()

        for (packageInfo in installedPackages) {
            val appInfo = packageInfo.applicationInfo ?: continue
            val isSystemApp = (appInfo.flags and ApplicationInfo.FLAG_SYSTEM) != 0
            if (isSystemApp) continue

            val packageName = packageInfo.packageName
            val appName = appInfo.loadLabel(pm).toString()
            val versionName = packageInfo.versionName ?: "1.0"
            val targetSdk = appInfo.targetSdkVersion
            val installerPkg = getInstallerPackage(packageName)
            val isSideloaded = isSideloadedSource(installerPkg)
            val installerName = formatInstallerName(installerPkg)
            val permissions = getPermissionsList(packageInfo)
            val hasAccessibility = accessibilityPackages.contains(packageName)
            val isDeviceAdmin = adminPackages.contains(packageName)
            val sha256Signature = getSignatureSha256(packageInfo)
            val reasons = buildRiskReasons(
                permissions, isSideloaded, hasAccessibility, isDeviceAdmin, targetSdk
            )
            val riskScore = calculateRiskScore(
                permissions, isSideloaded, hasAccessibility, isDeviceAdmin, targetSdk
            )

            appList.add(
                mapOf(
                    "packageName" to packageName,
                    "appName" to appName,
                    "versionName" to versionName,
                    "targetSdk" to targetSdk,
                    "installerName" to installerName,
                    "sha256Signature" to sha256Signature,
                    "isSideloaded" to isSideloaded,
                    "riskScore" to riskScore,
                    "permissions" to permissions,
                    "riskReasons" to reasons,
                    "hasAccessibility" to hasAccessibility,
                    "isDeviceAdmin" to isDeviceAdmin
                )
            )
        }

        return appList.sortedByDescending { it["riskScore"] as Int }
    }

    fun openAppSettings(packageName: String): Boolean {
        return try {
            val intent = Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS).apply {
                data = Uri.fromParts("package", packageName, null)
                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            }
            context.startActivity(intent)
            true
        } catch (e: Exception) {
            false
        }
    }

    private fun getInstallerPackage(packageName: String): String? {
        val pm = context.packageManager
        return try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
                pm.getInstallSourceInfo(packageName).installingPackageName
            } else {
                @Suppress("DEPRECATION")
                pm.getInstallerPackageName(packageName)
            }
        } catch (_: Exception) {
            null
        }
    }

    private fun isSideloadedSource(installer: String?): Boolean {
        if (installer == null) return true
        val trusted = setOf(
            "com.android.vending",
            "com.google.android.feedback",
            "com.sec.android.app.samsungapps",
            "com.xiaomi.market",
            "com.huawei.appmarket"
        )
        return !trusted.contains(installer)
    }

    private fun formatInstallerName(installer: String?): String {
        return when (installer) {
            null -> "APK Externo / Sideload"
            "com.android.vending", "com.google.android.feedback" -> "Google Play Store"
            "com.sec.android.app.samsungapps" -> "Samsung Galaxy Store"
            "com.xiaomi.market" -> "Xiaomi GetApps"
            "com.huawei.appmarket" -> "Huawei AppGallery"
            else -> "Instalador: $installer"
        }
    }

    @Suppress("DEPRECATION")
    private fun getSignatureSha256(packageInfo: PackageInfo): String {
        return try {
            val certBytes = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
                val si = packageInfo.signingInfo
                val sigs = si?.apkContentsSigners ?: si?.signingCertificateHistory
                sigs?.firstOrNull()?.toByteArray()
            } else {
                packageInfo.signatures?.firstOrNull()?.toByteArray()
            } ?: return ""

            val digest = MessageDigest.getInstance("SHA-256").digest(certBytes)
            digest.joinToString(":") { "%02X".format(it) }
        } catch (_: Exception) {
            ""
        }
    }

    private fun getPermissionsList(packageInfo: PackageInfo): List<String> {
        val requested = packageInfo.requestedPermissions ?: return emptyList()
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
        return requested.filter { sensitivePermissions.contains(it) }
    }

    private fun getActiveAccessibilityServices(): Set<String> {
        return try {
            val am = context.getSystemService(Context.ACCESSIBILITY_SERVICE) as? AccessibilityManager
                ?: return emptySet()
            val enabledServices = am.getEnabledAccessibilityServiceList(
                AccessibilityServiceInfo.FEEDBACK_ALL_MASK
            )
            enabledServices.mapNotNull { it.resolveInfo?.serviceInfo?.packageName }.toSet()
        } catch (_: Exception) {
            emptySet()
        }
    }

    private fun getDeviceAdminPackages(): Set<String> {
        return try {
            val dpm = context.getSystemService(Context.DEVICE_POLICY_SERVICE) as? DevicePolicyManager
                ?: return emptySet()
            dpm.activeAdmins?.map { it.packageName }?.toSet() ?: emptySet()
        } catch (_: Exception) {
            emptySet()
        }
    }

    private fun buildRiskReasons(
        permissions: List<String>,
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
        if (permissions.contains("android.permission.REQUEST_INSTALL_PACKAGES")) {
            reasons.add("Puede instalar otros APK (+15)")
        }
        if (permissions.contains("android.permission.SYSTEM_ALERT_WINDOW")) {
            reasons.add("Superposición de pantalla / Overlay (+15)")
        }
        if (permissions.contains("android.permission.READ_SMS") ||
            permissions.contains("android.permission.RECEIVE_SMS")
        ) {
            reasons.add("Lectura de SMS / códigos OTP (+15)")
        }
        if (permissions.contains("android.permission.ACCESS_BACKGROUND_LOCATION")) {
            reasons.add("Ubicación en segundo plano (+15)")
        }
        return reasons
    }

    private fun calculateRiskScore(
        permissions: List<String>,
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
        if (permissions.contains("android.permission.REQUEST_INSTALL_PACKAGES")) score += 15
        if (permissions.contains("android.permission.SYSTEM_ALERT_WINDOW")) score += 15
        if (permissions.contains("android.permission.READ_SMS") ||
            permissions.contains("android.permission.RECEIVE_SMS")
        ) score += 15
        if (permissions.contains("android.permission.RECORD_AUDIO")) score += 10
        if (permissions.contains("android.permission.CAMERA")) score += 10
        if (permissions.contains("android.permission.ACCESS_BACKGROUND_LOCATION")) score += 15
        return score.coerceAtMost(100)
    }
}
