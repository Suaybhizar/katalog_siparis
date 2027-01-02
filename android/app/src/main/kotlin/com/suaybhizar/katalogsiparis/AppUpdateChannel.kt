package com.suaybhizar.katalogsiparis

import android.app.Activity
import android.content.ActivityNotFoundException
import android.content.Intent
import android.content.pm.PackageInfo
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.provider.Settings
import androidx.core.content.FileProvider
import androidx.core.content.pm.PackageInfoCompat
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.security.MessageDigest

/** image_picker ve file_picker'in saglayicilariyla manifest'te cakismasin diye ayri sinif. */
class UpdateFileProvider : FileProvider()

/**
 * Indirilen guncellemeyi denetler ve Android'in kurulum ekranini acar.
 * Karsiligi: lib/features/app_update/data/package_update_repository.dart
 *
 * Kurulum ekrani ancak paket bu uygulamanin daha yeni surumuyse ve ayni anahtarla imzalandiysa acilir.
 */
class AppUpdateChannel(private val activity: Activity) {
    private val packageManager get() = activity.packageManager

    fun register(messenger: BinaryMessenger) {
        MethodChannel(messenger, "katalog_siparis/app_update").setMethodCallHandler { call, result ->
            when (call.method) {
                "install" -> install(call, result)
                "openInstallSettings" -> openInstallSettings(result)
                else -> result.notImplemented()
            }
        }
    }

    private fun install(call: MethodCall, result: MethodChannel.Result) {
        val file = call.argument<String>("path")?.let { File(it).canonicalFile }
        val folder = File(activity.cacheDir, FOLDER).canonicalFile
        if (file == null || file.parentFile != folder || !file.isFile) {
            return result.error("package", null, null)
        }
        rejectionOf(file)?.let { return result.error(it, null, null) }

        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O && !packageManager.canRequestPackageInstalls()) {
            return result.error("permission", null, null)
        }

        val uri = FileProvider.getUriForFile(activity, "${activity.packageName}.app_update", file)
        val intent = Intent(Intent.ACTION_VIEW)
            .setDataAndType(uri, "application/vnd.android.package-archive")
            .addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
        start(intent, result)
    }

    /** Reddetme nedeni; paket kurulabilirse null. */
    private fun rejectionOf(file: File): String? {
        val installed = packageManager.getPackageInfo(activity.packageName, signatureFlags)
        val candidate = packageManager.getPackageArchiveInfo(file.path, signatureFlags) ?: return "package"
        if (candidate.packageName != installed.packageName) return "package"
        if (PackageInfoCompat.getLongVersionCode(candidate) <= PackageInfoCompat.getLongVersionCode(installed)) {
            return "version"
        }
        val signers = signersOf(installed)
        // Imza okunamazsa da kurulmaz.
        return if (signers.isEmpty() || signers != signersOf(candidate)) "signature" else null
    }

    @Suppress("DEPRECATION")
    private val signatureFlags
        get() = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
            PackageManager.GET_SIGNING_CERTIFICATES
        } else {
            PackageManager.GET_SIGNATURES
        }

    @Suppress("DEPRECATION")
    private fun signersOf(info: PackageInfo): Set<String> {
        val signatures = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
            info.signingInfo?.apkContentsSigners
        } else {
            info.signatures
        }
        return signatures.orEmpty().map { signature ->
            MessageDigest.getInstance("SHA-256").digest(signature.toByteArray())
                .joinToString("") { "%02x".format(it) }
        }.toSet()
    }

    private fun openInstallSettings(result: MethodChannel.Result) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return result.success(null)
        start(
            Intent(
                Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES,
                Uri.fromParts("package", activity.packageName, null),
            ),
            result,
        )
    }

    private fun start(intent: Intent, result: MethodChannel.Result) {
        try {
            activity.startActivity(intent)
            result.success(null)
        } catch (e: ActivityNotFoundException) {
            result.error("unavailable", null, null)
        }
    }

    private companion object {
        /** res/xml/app_update_paths.xml ile ayni. */
        const val FOLDER = "updates"
    }
}
