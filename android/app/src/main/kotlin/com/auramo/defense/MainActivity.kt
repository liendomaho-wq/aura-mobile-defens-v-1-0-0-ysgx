package com.auramo.defense

import android.content.Intent
import android.net.Uri
import androidx.activity.result.contract.ActivityResultContracts
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity: FlutterActivity() {
    private val CHANNEL = "com.auramo.defense/native"
    private var pendingResult: MethodChannel.Result? = null
    private lateinit var fileInspector: FileAndApkInspector
    private lateinit var networkTrustInspector: NetworkTrustInspector
    private lateinit var appAuditor: AppAuditor

    private val openDocumentLauncher = registerForActivityResult(ActivityResultContracts.OpenDocument()) { uri: Uri? ->
        if (uri != null) {
            val resultData = fileInspector.inspectUri(uri)
            pendingResult?.success(resultData)
        } else {
            pendingResult?.success(null)
        }
        pendingResult = null
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        fileInspector = FileAndApkInspector(this)
        networkTrustInspector = NetworkTrustInspector(this)
        appAuditor = AppAuditor(this)

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL).setMethodCallHandler { call, result ->
            when (call.method) {
                "pickAndInspectFile" -> {
                    pendingResult = result
                    openDocumentLauncher.launch(arrayOf("*/*"))
                }
                "inspectNetworkTrust" -> {
                    result.success(networkTrustInspector.inspectNetworkTrust())
                }
                "getInstalledApps" -> {
                    result.success(appAuditor.getInstalledApps())
                }
                "startVpnService" -> {
                    val intent = Intent(this, AuraVpnService::class.java).apply {
                        action = AuraVpnService.ACTION_CONNECT
                    }
                    startService(intent)
                    result.success(true)
                }
                "stopVpnService" -> {
                    val intent = Intent(this, AuraVpnService::class.java).apply {
                        action = AuraVpnService.ACTION_DISCONNECT
                    }
                    startService(intent)
                    result.success(true)
                }
                else -> result.notImplemented()
            }
        }
    }
}