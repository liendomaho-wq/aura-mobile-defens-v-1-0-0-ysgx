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
            val permissionStates = getPermissionStates(packageInfo)
            val permissions = permissionStates.map { it.name }
            val grantedPermissions = permissionStates.filter { it.granted }.map { it.name }
            val declaredOnlyPermissions = permissionStates.filter { !it.granted }.map { it.name }
            val hasAccessibility = accessibilityPackages.contains(packageName)
            val isDeviceAdmin = adminPackages.contains(packageName)
            val sha256Signature = getSignatureSha256(packageInfo)
            val reasons = AppPermissionAudit.buildRiskReasons(
                permissionStates, isSideloaded, hasAccessibility, isDeviceAdmin, targetSdk
            )
            val riskScore = AppPermissionAudit.calculateRiskScore(
                permissionStates, isSideloaded, hasAccessibility, isDeviceAdmin, targetSdk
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
                    "grantedPermissions" to grantedPermissions,
                    "declaredOnlyPermissions" to declaredOnlyPermissions,
                    "permissionDetails" to permissionStates.map {
                        mapOf(
                            "name" to it.name,
                            "granted" to it.granted,
                            "grantKnown" to it.grantKnown
                        )
                    },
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

    private fun getPermissionStates(packageInfo: PackageInfo): List<AppPermissionAudit.PermissionState> {
        return AppPermissionAudit.classify(
            packageInfo.requestedPermissions,
            packageInfo.requestedPermissionsFlags,
            PackageInfo.REQUESTED_PERMISSION_GRANTED
        )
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
}
