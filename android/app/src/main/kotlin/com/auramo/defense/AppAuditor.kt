package com.auramo.defense

import android.accessibilityservice.AccessibilityServiceInfo
import android.content.Context
import android.content.Intent
import android.content.pm.ApplicationInfo
import android.content.pm.PackageInfo
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.provider.Settings
import android.view.accessibility.AccessibilityManager

class AppAuditor(private val context: Context) {

    fun getInstalledApps(): List<Map<String, Any>> {
        val pm = context.packageManager
        val installedPackages = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            pm.getInstalledPackages(
                PackageManager.PackageInfoFlags.of(PackageManager.GET_PERMISSIONS.toLong())
            )
        } else {
            @Suppress("DEPRECATION")
            pm.getInstalledPackages(PackageManager.GET_PERMISSIONS)
        }

        val accessibilityPackages = getActiveAccessibilityServices()
        val appList = mutableListOf<Map<String, Any>>()

        for (packageInfo in installedPackages) {
            val appInfo = packageInfo.applicationInfo ?: continue
            val isSystemApp = (appInfo.flags and ApplicationInfo.FLAG_SYSTEM) != 0
            if (isSystemApp) continue

            val packageName = packageInfo.packageName
            val appName = appInfo.loadLabel(pm).toString()
            val isSideloaded = checkIsSideloaded(packageName)
            val permissions = getPermissionsList(packageInfo)
            val hasAccessibility = accessibilityPackages.contains(packageName)
            val riskScore = calculateRiskScore(permissions, isSideloaded, hasAccessibility)

            appList.add(
                mapOf(
                    "packageName" to packageName,
                    "appName" to appName,
                    "isSideloaded" to isSideloaded,
                    "riskScore" to riskScore,
                    "permissions" to permissions,
                    "hasAccessibility" to hasAccessibility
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

    private fun checkIsSideloaded(packageName: String): Boolean {
        val pm = context.packageManager
        return try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
                val sourceInfo = pm.getInstallSourceInfo(packageName)
                val installer = sourceInfo.installingPackageName
                installer == null ||
                    (installer != "com.android.vending" && installer != "com.google.android.feedback")
            } else {
                @Suppress("DEPRECATION")
                val installer = pm.getInstallerPackageName(packageName)
                installer == null || installer != "com.android.vending"
            }
        } catch (e: Exception) {
            true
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
            "android.permission.SYSTEM_ALERT_WINDOW",
            "android.permission.BIND_ACCESSIBILITY_SERVICE"
        )
        return requested.filter { sensitivePermissions.contains(it) }
    }

    private fun getActiveAccessibilityServices(): Set<String> {
        val am = context.getSystemService(Context.ACCESSIBILITY_SERVICE) as? AccessibilityManager
            ?: return emptySet()
        val enabledServices = am.getEnabledAccessibilityServiceList(
            AccessibilityServiceInfo.FEEDBACK_ALL_MASK
        )
        return enabledServices.mapNotNull { it.resolveInfo?.serviceInfo?.packageName }.toSet()
    }

    private fun calculateRiskScore(
        permissions: List<String>,
        isSideloaded: Boolean,
        hasAccessibility: Boolean
    ): Int {
        var score = 10
        if (isSideloaded) score += 30
        if (hasAccessibility) score += 35
        if (permissions.contains("android.permission.SYSTEM_ALERT_WINDOW")) score += 20
        if (permissions.contains("android.permission.READ_SMS") ||
            permissions.contains("android.permission.RECEIVE_SMS")
        ) score += 15
        if (permissions.contains("android.permission.RECORD_AUDIO")) score += 10
        if (permissions.contains("android.permission.CAMERA")) score += 10
        if (permissions.contains("android.permission.ACCESS_BACKGROUND_LOCATION")) score += 15
        return score.coerceAtMost(100)
    }
}
