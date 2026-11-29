package com.auramo.defense

import android.content.Context
import android.content.pm.PackageManager
import android.net.Uri
import java.io.InputStream
import java.security.MessageDigest

class FileAndApkInspector(private val context: Context) {

    fun inspectUri(uri: Uri): Map<String, Any?> {
        val sha256 = calculateSHA256(uri)
        val apkDetails = tryInspectApk(uri)
        
        val result = mutableMapOf<String, Any?>(
            "uri" to uri.toString(),
            "sha256" to sha256,
            "isApk" to (apkDetails != null)
        )
        
        if (apkDetails != null) {
            result.putAll(apkDetails)
        }
        
        return result
    }

    private fun calculateSHA256(uri: Uri): String {
        return try {
            val digest = MessageDigest.getInstance("SHA-256")
            val inputStream: InputStream? = context.contentResolver.openInputStream(uri)
            val buffer = ByteArray(8192)
            var bytesRead: Int
            if (inputStream != null) {
                while (inputStream.read(buffer).also { bytesRead = it } != -1) {
                    digest.update(buffer, 0, bytesRead)
                }
                inputStream.close()
                digest.digest().joinToString("") { "%02x".format(it) }
            } else {
                "ERROR_CANNOT_READ"
            }
        } catch (e: Exception) {
            "ERROR: ${e.message}"
        }
    }

    private fun tryInspectApk(uri: Uri): Map<String, Any?>? {
        return try {
            val tempFile = java.io.File(context.cacheDir, "temp_inspect.apk")
            context.contentResolver.openInputStream(uri)?.use { input ->
                tempFile.outputStream().use { output ->
                    input.copyTo(output)
                }
            }
            
            val pm = context.packageManager
            val flags = PackageManager.GET_PERMISSIONS or PackageManager.GET_SIGNATURES
            val info = pm.getPackageArchiveInfo(tempFile.absolutePath, flags)
            
            tempFile.delete()
            
            if (info != null) {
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
                    it.contains("WRITE_EXTERNAL_STORAGE")
                }
                
                mapOf(
                    "packageName" to info.packageName,
                    "versionName" to (info.versionName ?: "Unknown"),
                    "versionCode" to info.versionCode,
                    "permissionsCount" to permissions.size,
                    "dangerousPermissions" to dangerousPerms,
                    "signaturesCount" to (info.signatures?.size ?: 0)
                )
            } else null
        } catch (e: Exception) {
            null
        }
    }
}