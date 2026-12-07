package com.annan.wifi

import android.Manifest
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.os.PowerManager
import android.provider.Settings
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel

/**
 * Owns the native side of the app: Wi-Fi join, notifications, the background
 * watcher and the GitHub self-updater. Flutter talks to each of them through a
 * small method channel; one event channel pushes state back.
 */
class MainActivity : FlutterActivity() {
    companion object {
        const val EXTRA_ACTION = "annan_action"
        private const val REQ_NOTIFICATIONS = 7101
    }

    private var eventSink: EventChannel.EventSink? = null
    private var pendingAction: String? = null
    private val main = Handler(Looper.getMainLooper())

    private lateinit var wifi: PortalWifi
    private lateinit var notifier: Notifier
    private lateinit var updater: Updater

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        notifier = Notifier(this)
        notifier.ensureChannels()
        wifi = PortalWifi(this) { type, data -> emit(type, data) }
        updater = Updater(this) { data -> emit("update", data) }
        pendingAction = intent?.getStringExtra(EXTRA_ACTION)

        val messenger = flutterEngine.dartExecutor.binaryMessenger

        EventChannel(messenger, "annan/events").setStreamHandler(object : EventChannel.StreamHandler {
            override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
                eventSink = events
                val action = pendingAction
                if (action != null) {
                    pendingAction = null
                    emit("action", mapOf("action" to action))
                }
            }

            override fun onCancel(arguments: Any?) {
                eventSink = null
            }
        })

        MethodChannel(messenger, "annan/wifi").setMethodCallHandler { call, result ->
            when (call.method) {
                "status" -> result.success(wifi.status())
                "reachable" -> runAsync(result) { wifi.probePortal() }
                "connect" -> {
                    wifi.connect(
                        call.argument<String>("ssid") ?: "",
                        call.argument<String>("password") ?: "",
                    )
                    result.success(null)
                }
                "disconnect" -> {
                    wifi.disconnect()
                    result.success(null)
                }
                "setPortalUrl" -> {
                    wifi.setPortalUrl(call.argument<String>("url") ?: "")
                    result.success(null)
                }
                "openWifiSettings" -> {
                    startActivity(Intent(Settings.ACTION_WIFI_SETTINGS))
                    result.success(null)
                }
                "share" -> {
                    shareText(call.argument<String>("text") ?: "")
                    result.success(true)
                }
                else -> result.notImplemented()
            }
        }

        MethodChannel(messenger, "annan/notify").setMethodCallHandler { call, result ->
            when (call.method) {
                "allowed" -> result.success(notifier.allowed())
                "request" -> {
                    requestNotificationPermission()
                    result.success(null)
                }
                "show" -> {
                    notifier.show(
                        call.argument<Int>("id") ?: 1,
                        call.argument<String>("channel") ?: Notifier.CH_ALERTS,
                        call.argument<String>("title") ?: "Annan Wi-Fi",
                        call.argument<String>("body") ?: "",
                    )
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }

        MethodChannel(messenger, "annan/watch").setMethodCallHandler { call, result ->
            when (call.method) {
                "enabled" -> result.success(WifiWatchService.isEnabled(this))
                "set" -> {
                    val on = call.argument<Boolean>("enabled") ?: false
                    if (on) WifiWatchService.start(this) else WifiWatchService.stop(this)
                    result.success(on)
                }
                else -> result.notImplemented()
            }
        }

        MethodChannel(messenger, "annan/update").setMethodCallHandler { call, result ->
            when (call.method) {
                "status" -> result.success(updater.status())
                "check" -> updater.checkNow { status -> main.post { result.success(status) } }
                "install" -> {
                    updater.installPending()
                    result.success(null)
                }
                "openInstallSettings" -> {
                    if (Build.VERSION.SDK_INT >= 26) {
                        runCatching {
                            startActivity(
                                Intent(
                                    Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES,
                                    Uri.parse("package:$packageName"),
                                )
                            )
                        }
                    }
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }

        MethodChannel(messenger, "annan/app").setMethodCallHandler { call, result ->
            when (call.method) {
                "version" -> result.success(versionName())
                "consumeAction" -> {
                    val action = pendingAction
                    pendingAction = null
                    result.success(action)
                }
                "openUrl" -> {
                    val url = call.argument<String>("url")
                    if (!url.isNullOrBlank()) {
                        runCatching {
                            startActivity(Intent(Intent.ACTION_VIEW, Uri.parse(url)))
                        }
                    }
                    result.success(null)
                }
                "batteryOptimized" -> result.success(batteryOptimized())
                "requestIgnoreBattery" -> {
                    requestIgnoreBattery()
                    result.success(null)
                }
                "openAppSettings" -> {
                    runCatching {
                        startActivity(
                            Intent(
                                Settings.ACTION_APPLICATION_DETAILS_SETTINGS,
                                Uri.parse("package:$packageName"),
                            )
                        )
                    }
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }

        // Downloads a newer release if one exists; installing happens on the
        // next launch (or from Settings). Restores the watcher after a restart.
        updater.run()
        if (WifiWatchService.isEnabled(this)) WifiWatchService.start(this)
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        val action = intent.getStringExtra(EXTRA_ACTION) ?: return
        if (eventSink != null) {
            emit("action", mapOf("action" to action))
        } else {
            pendingAction = action
        }
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray,
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode == REQ_NOTIFICATIONS) {
            emit("permission", mapOf("notifications" to notifier.allowed()))
        }
    }

    override fun onDestroy() {
        wifi.release()
        super.onDestroy()
    }

    /** True when Android may still pause or kill the background watcher. */
    private fun batteryOptimized(): Boolean = try {
        val power = getSystemService(PowerManager::class.java)
        !power.isIgnoringBatteryOptimizations(packageName)
    } catch (_: Exception) {
        false
    }

    private fun requestIgnoreBattery() {
        if (!batteryOptimized()) return
        val direct = Intent(
            Settings.ACTION_REQUEST_IGNORE_BATTERY_OPTIMIZATIONS,
            Uri.parse("package:$packageName"),
        )
        val opened = runCatching { startActivity(direct) }.isSuccess
        if (!opened) {
            runCatching { startActivity(Intent(Settings.ACTION_IGNORE_BATTERY_OPTIMIZATION_SETTINGS)) }
        }
    }

    private fun requestNotificationPermission() {        if (Build.VERSION.SDK_INT >= 33 &&
            checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) != PackageManager.PERMISSION_GRANTED
        ) {
            requestPermissions(arrayOf(Manifest.permission.POST_NOTIFICATIONS), REQ_NOTIFICATIONS)
        } else {
            emit("permission", mapOf("notifications" to notifier.allowed()))
        }
    }

    private fun shareText(text: String) {
        val send = Intent(Intent.ACTION_SEND).apply {
            type = "text/plain"
            putExtra(Intent.EXTRA_TEXT, text)
        }
        startActivity(Intent.createChooser(send, "Share the Wi-Fi"))
    }

    private fun versionName(): String = try {
        packageManager.getPackageInfo(packageName, 0).versionName ?: ""
    } catch (_: Exception) {
        ""
    }

    private fun <T> runAsync(result: MethodChannel.Result, block: () -> T) {
        Thread {
            try {
                val value = block()
                main.post { runCatching { result.success(value) } }
            } catch (e: Exception) {
                main.post { runCatching { result.error("native", e.message, null) } }
            }
        }.start()
    }

    private fun emit(type: String, data: Map<String, Any?>) {
        val payload = HashMap<String, Any?>(data.size + 1)
        payload.putAll(data)
        payload["type"] = type
        main.post { eventSink?.success(payload) }
    }
}
