package com.annan.wifi

import android.app.Activity
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.pm.PackageInstaller
import android.net.ConnectivityManager
import android.net.NetworkCapabilities
import android.os.Build
import org.json.JSONObject
import java.io.File
import java.io.InputStream
import java.net.HttpURLConnection
import java.net.URL
import java.security.MessageDigest
import kotlin.concurrent.thread

/**
 * Self-update from the latest GitHub release (the app is not on the Play Store).
 *
 * On each launch:
 *  1. If an earlier launch downloaded the APK of a newer version, hand it to
 *     Android's installer. Android always asks the user to confirm.
 *  2. In the background, check the latest release. If it is newer and Wi-Fi is
 *     available, download its APK for the next launch.
 *
 * This is the same mechanism as AST Tube: a signed APK attached to a GitHub
 * release, verified by size and (when GitHub provides it) SHA-256.
 */
class Updater(
    private val activity: Activity,
    private val onUpdate: (Map<String, Any?>) -> Unit,
) {
    companion object {
        const val LATEST_RELEASE =
            "https://api.github.com/repos/01annanogero-coder/annan-wifi-app/releases/latest"
    }

    private val dir = File(activity.filesDir, "updates")
    private val current = try {
        activity.packageManager.getPackageInfo(activity.packageName, 0).versionName ?: "0"
    } catch (_: Exception) {
        "0"
    }

    @Volatile private var latest: String? = null
    @Volatile private var ready = false
    @Volatile private var checking = false
    @Volatile private var error: String? = null
    @Volatile private var notes: String? = null

    fun status(): Map<String, Any?> = mapOf(
        "current" to current,
        "latest" to latest,
        "ready" to ready,
        "checking" to checking,
        "error" to error,
        "notes" to notes,
        "canInstall" to canInstall(),
    )

    private fun canInstall(): Boolean =
        Build.VERSION.SDK_INT < 26 || activity.packageManager.canRequestPackageInstalls()

    fun run() {
        val apk = pendingApk()
        if (apk != null) {
            if (newer(versionOf(apk), current)) install(apk) else dir.deleteRecursively()
        }
        thread(isDaemon = true, name = "annan-updater") {
            runCatching { download() }
        }
    }

    fun checkNow(callback: (Map<String, Any?>) -> Unit) {
        if (checking) {
            callback(status())
            return
        }
        thread(isDaemon = true, name = "annan-updater-check") {
            runCatching { download() }
            callback(status())
        }
    }

    fun installPending() {
        val apk = pendingApk() ?: return
        if (newer(versionOf(apk), current)) install(apk) else {
            dir.deleteRecursively()
            ready = false
            onUpdate(status())
        }
    }

    private fun download() {
        if (checking) return
        checking = true
        error = null
        onUpdate(status())
        try {
            if (!wifiAvailable()) {
                error = "Connect to Wi-Fi to check for updates"
                return
            }
            val release = JSONObject(
                open(LATEST_RELEASE).use { it.readBytes().decodeToString() }
            )
            val version = release.getString("tag_name").removePrefix("v")
            latest = version
            notes = release.optString("body").takeIf { it.isNotBlank() }
            if (!newer(version, current)) {
                ready = false
                return
            }

            val target = File(dir, "AnnanWiFi-$version.apk")
            if (target.exists()) {
                ready = true
                return
            }

            val assets = release.getJSONArray("assets")
            var apk: JSONObject? = null
            for (i in 0 until assets.length()) {
                val asset = assets.getJSONObject(i)
                if (asset.getString("name").endsWith(".apk")) {
                    apk = asset
                    break
                }
            }
            if (apk == null) {
                error = "The latest release has no APK"
                return
            }

            dir.mkdirs()
            val part = File(dir, "download.part")
            open(apk.getString("browser_download_url")).use { input ->
                part.outputStream().use { input.copyTo(it) }
            }
            // GitHub lists each asset's size and, for newer uploads, its SHA-256.
            val digest = apk.optString("digest")
            val sizeOk = part.length() == apk.getLong("size")
            val hashOk = !digest.startsWith("sha256:") ||
                sha256(part) == digest.removePrefix("sha256:")
            if (!sizeOk || !hashOk) {
                part.delete()
                error = "Download failed its size or checksum check"
                return
            }
            dir.listFiles()?.filter { it.name.endsWith(".apk") }?.forEach { it.delete() }
            part.renameTo(target)
            ready = true
        } catch (e: Exception) {
            error = e.message ?: "Could not check for updates"
        } finally {
            checking = false
            onUpdate(status())
        }
    }

    // A PackageInstaller session goes straight to the system "update this app?"
    // prompt. (Opening the APK with ACTION_VIEW instead lets any app that claims
    // APK files into an "Open with" chooser.)
    private fun install(apk: File) = thread(name = "annan-updater-install") {
        try {
            val installer = activity.packageManager.packageInstaller
            val params = PackageInstaller.SessionParams(PackageInstaller.SessionParams.MODE_FULL_INSTALL)
            params.setAppPackageName(activity.packageName)
            val id = installer.createSession(params)
            installer.openSession(id).use { session ->
                session.openWrite("update.apk", 0, apk.length()).use { out ->
                    apk.inputStream().use { it.copyTo(out) }
                    session.fsync(out)
                }
                val mutable = if (Build.VERSION.SDK_INT >= 31) PendingIntent.FLAG_MUTABLE else 0
                val result = PendingIntent.getBroadcast(
                    activity,
                    id,
                    Intent(activity, UpdateInstallReceiver::class.java),
                    PendingIntent.FLAG_UPDATE_CURRENT or mutable,
                )
                session.commit(result.intentSender)
            }
        } catch (_: Exception) {
            // Try again next launch; Android may also need "install unknown
            // apps" permission for this app, which the user grants once.
        }
    }

    private fun pendingApk(): File? =
        dir.listFiles()?.firstOrNull { it.name.endsWith(".apk") }

    private fun wifiAvailable(): Boolean {
        val cm = activity.getSystemService(ConnectivityManager::class.java)
        return cm.allNetworks.any {
            cm.getNetworkCapabilities(it)?.hasTransport(NetworkCapabilities.TRANSPORT_WIFI) == true
        }
    }

    private fun open(url: String): InputStream {
        val conn = URL(url).openConnection() as HttpURLConnection
        conn.connectTimeout = 15_000
        conn.readTimeout = 30_000
        conn.setRequestProperty("Accept", "application/vnd.github+json")
        conn.setRequestProperty("User-Agent", "AnnanWiFi/$current")
        if (conn.responseCode != 200) throw IllegalStateException("HTTP ${conn.responseCode}")
        return conn.inputStream
    }

    private fun sha256(file: File): String {
        val md = MessageDigest.getInstance("SHA-256")
        file.inputStream().use { input ->
            val buffer = ByteArray(1 shl 16)
            while (true) {
                val n = input.read(buffer)
                if (n < 0) break
                md.update(buffer, 0, n)
            }
        }
        return md.digest().joinToString("") { "%02x".format(it) }
    }

    private fun versionOf(apk: File): String =
        apk.name.removePrefix("AnnanWiFi-").removeSuffix(".apk")

    private fun newer(a: String, b: String): Boolean {
        val pa = a.split('+', '-').first().split('.').map { it.toIntOrNull() ?: 0 }
        val pb = b.split('+', '-').first().split('.').map { it.toIntOrNull() ?: 0 }
        for (i in 0 until maxOf(pa.size, pb.size)) {
            val x = pa.getOrElse(i) { 0 }
            val y = pb.getOrElse(i) { 0 }
            if (x != y) return x > y
        }
        return false
    }
}

/** Android reports the install session here; it asks us to show its confirmation screen. */
class UpdateInstallReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        if (intent.getIntExtra(PackageInstaller.EXTRA_STATUS, -1) !=
            PackageInstaller.STATUS_PENDING_USER_ACTION
        ) {
            return
        }
        val confirm = if (Build.VERSION.SDK_INT >= 33) {
            intent.getParcelableExtra(Intent.EXTRA_INTENT, Intent::class.java)
        } else {
            @Suppress("DEPRECATION")
            intent.getParcelableExtra(Intent.EXTRA_INTENT)
        }
        confirm?.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)?.let { context.startActivity(it) }
    }
}
