package com.nimantran.app

import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import androidx.core.content.FileProvider
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File

class MainActivity : FlutterActivity() {
    companion object {
        private const val WHATSAPP_CHANNEL = "com.nimantran.app/whatsapp"
        private const val WHATSAPP_PKG = "com.whatsapp"
        private const val WHATSAPP_BUSINESS_PKG = "com.whatsapp.w4b"
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, WHATSAPP_CHANNEL)
            .setMethodCallHandler { call, result ->
                if (call.method == "shareToWhatsApp") {
                    val filePaths = call.argument<List<String>>("filePaths") ?: emptyList()
                    val message = call.argument<String>("message") ?: ""
                    val mobile = call.argument<String>("mobile") ?: ""
                    val sent = shareToWhatsApp(filePaths, message, mobile)
                    result.success(sent)
                } else {
                    result.notImplemented()
                }
            }
    }

    private fun resolveWhatsAppPackage(): String? {
        val pm = packageManager
        for (pkg in listOf(WHATSAPP_PKG, WHATSAPP_BUSINESS_PKG)) {
            try {
                pm.getPackageInfo(pkg, PackageManager.GET_ACTIVITIES)
                return pkg
            } catch (_: PackageManager.NameNotFoundException) {
                // Try next package
            }
        }
        return null
    }

    private fun mimeTypeFor(paths: List<String>): String {
        if (paths.isEmpty()) return "text/plain"
        val lower = paths.map { it.lowercase() }
        if (lower.all { it.endsWith(".pdf") }) return "application/pdf"
        if (lower.all {
                it.endsWith(".jpg") || it.endsWith(".jpeg") ||
                    it.endsWith(".png") || it.endsWith(".webp")
            }
        ) {
            return "image/*"
        }
        return "*/*"
    }

    private fun shareToWhatsApp(
        filePaths: List<String>,
        message: String,
        mobile: String,
    ): Boolean {
        val targetPackage = resolveWhatsAppPackage() ?: return false
        val authority = "$packageName.fileprovider"
        val uris = ArrayList<Uri>()
        for (path in filePaths) {
            val file = File(path)
            if (file.exists()) {
                val uri = FileProvider.getUriForFile(this, authority, file)
                grantUriPermission(
                    targetPackage,
                    uri,
                    Intent.FLAG_GRANT_READ_URI_PERMISSION,
                )
                uris.add(uri)
            }
        }

        val intent = if (uris.size > 1) {
            Intent(Intent.ACTION_SEND_MULTIPLE).apply {
                putParcelableArrayListExtra(Intent.EXTRA_STREAM, uris)
            }
        } else {
            Intent(Intent.ACTION_SEND).apply {
                if (uris.size == 1) {
                    putExtra(Intent.EXTRA_STREAM, uris.first())
                }
            }
        }

        intent.apply {
            setPackage(targetPackage)
            type = mimeTypeFor(filePaths)
            if (message.isNotEmpty()) {
                putExtra(Intent.EXTRA_TEXT, message)
            }
            if (mobile.isNotEmpty()) {
                putExtra("jid", "$mobile@s.whatsapp.net")
            }
            addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
        }

        return try {
            startActivity(intent)
            true
        } catch (_: Exception) {
            false
        }
    }
}
