package com.auramo.defense

import android.content.Context
import android.content.pm.ApplicationInfo
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.provider.OpenableColumns
import java.io.InputStream
import java.security.MessageDigest

class FileAndApkInspector(private val context: Context) {

    fun inspectUri(uri: Uri): Map<String, Any?> {
        val meta = readFileMetadata(uri)
        val hashes = calculateHashes(uri)
        val apkDetails = tryInspectApk(uri)

        val result = mutableMapOf<String, Any?>(
            "uri" to uri.toString(),
            "fileName" to meta.first,
            "fileSizeBytes" to meta.second,
            "sha256" to hashes.first,
            "md5" to hashes.second,
            "isApk" to (apkDetails != null)
        )

        if (apkDetails != null) {
            result.putAll(apkDetails)
        }

        return result
    }

    private fun readFileMetadata(uri: Uri): Pair<String, Long> {
        var name = uri.lastPathSegment ?: "archivo"
        var size = 0L
        try {
            context.contentResolver.query(uri, null, null, null, null)?.use { cursor ->
                if (cursor.moveToFirst()) {
                    val nameIdx = cursor.getColumnIndex(OpenableColumns.DISPLAY_NAME)
                    val sizeIdx = cursor.getColumnIndex(OpenableColumns.SIZE)
                    if (nameIdx >= 0) name = cursor.getString(nameIdx) ?: name
                    if (sizeIdx >= 0) size = cursor.getLong(sizeIdx)
                }
            }
        } catch (_: Exception) {}
        return Pair(name, size)
    }

    private fun calculateHashes(uri: Uri): Pair<String, String> {
        return try {
            val sha256 = MessageDigest.getInstance("SHA-256")
            val md5 = MessageDigest.getInstance("MD5")
            val inputStream: InputStream? = context.contentResolver.openInputStream(uri)
            val buffer = ByteArray(8192)
            var bytesRead: Int
            if (inputStream != null) {
                while (inputStream.read(buffer).also { bytesRead = it } != -1) {
                    sha256.update(buffer, 0, bytesRead)
                    md5.update(buffer, 0, bytesRead)
                }
                inputStream.close()
                val s = sha256.digest().joinToString("") { "%02x".format(it) }
                val m = md5.digest().joinToString("") { "%02x".format(it) }
                Pair(s, m)
            } else {
                Pair("ERROR_CANNOT_READ", "ERROR_CANNOT_READ")
            }
        } catch (e: Exception) {
            Pair("ERROR: ${e.message}", "ERROR")
        }
    }

    @Suppress("DEPRECATION")
    private fun tryInspectApk(uri: Uri): Map<String, Any?>? {
        return try {
            val tempFile = java.io.File(context.cacheDir, "temp_inspect.apk")
            context.contentResolver.openInputStream(uri)?.use { input ->
                tempFile.outputStream().use { output ->
                    input.copyTo(output)
                }
            }

            val pm = context.packageManager
            val flags = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
                PackageManager.GET_PERMISSIONS or PackageManager.GET_SIGNING_CERTIFICATES
            } else {
                PackageManager.GET_PERMISSIONS or PackageManager.GET_SIGNATURES
            }
            val info = pm.getPackageArchiveInfo(tempFile.absolutePath, flags)

            if (info != null) {
                info.applicationInfo?.sourceDir = tempFile.absolutePath
                info.applicationInfo?.publicSourceDir = tempFile.absolutePath
                val appLabel = info.applicationInfo?.loadLabel(pm)?.toString() ?: info.packageName
                val minSdk = info.applicationInfo?.minSdkVersion ?: 0
                val targetSdk = info.applicationInfo?.targetSdkVersion ?: 0
                val isDebuggable = ((info.applicationInfo?.flags ?: 0) and ApplicationInfo.FLAG_DEBUGGABLE) != 0

                val certBytes = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
                    val si = info.signingInfo
                    (si?.apkContentsSigners ?: si?.signingCertificateHistory)?.firstOrNull()?.toByteArray()
                } else {
                    info.signatures?.firstOrNull()?.toByteArray()
                }
                val certSha256 = if (certBytes != null) {
                    MessageDigest.getInstance("SHA-256").digest(certBytes)
                        .joinToString(":") { "%02X".format(it) }
                } else null

                val permissions = info.requestedPermissions?.toList() ?: emptyList<String>()
                val dangerousPerms = permissions.filter {
                    it.contains("INSTALL_PACKAGES") ||
                        it.contains("SYSTEM_ALERT_WINDOW") ||
                        it.contains("READ_SMS") ||
                        it.contains("RECEIVE_SMS") ||
                        it.contains("SEND_SMS") ||
                        it.contains("CAMERA") ||
                        it.contains("RECORD_AUDIO") ||
                        it.contains("ACCESS_FINE_LOCATION") ||
                        it.contains("ACCESS_BACKGROUND_LOCATION") ||
                        it.contains("BIND_ACCESSIBILITY_SERVICE") ||
                        it.contains("MANAGE_EXTERNAL_STORAGE")
                }

                var risk = dangerousPerms.size * 12
                if (isDebuggable) risk += 30
                if (targetSdk in 1..28) risk += 15
                if (certSha256 == null) risk += 25
                risk = risk.coerceAtMost(100)

                tempFile.delete()
                mapOf(
                    "appLabel" to appLabel,
                    "packageName" to info.packageName,
                    "versionName" to (info.versionName ?: "Unknown"),
                    "versionCode" to info.versionCode,
                    "minSdk" to minSdk,
                    "targetSdk" to targetSdk,
                    "isDebuggable" to isDebuggable,
                    "certSha256" to certSha256,
                    "permissionsCount" to permissions.size,
                    "dangerousPermissions" to dangerousPerms,
                    "apkRiskScore" to risk
                )
            } else {
                tempFile.delete()
                null
            }
        } catch (_: Exception) {
            null
        }
    }
}
