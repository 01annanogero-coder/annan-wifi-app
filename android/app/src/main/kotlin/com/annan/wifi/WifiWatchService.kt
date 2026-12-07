package com.annan.wifi

import android.app.Service
import android.content.Context
import android.content.Intent
import android.content.pm.ServiceInfo
import android.os.Build
import android.os.IBinder
import org.json.JSONObject
import java.net.HttpURLConnection
import java.net.URL
import java.util.concurrent.Executors
import java.util.concurrent.ScheduledExecutorService
import java.util.concurrent.TimeUnit
import java.util.concurrent.atomic.AtomicBoolean

/**
 * Keeps watching the hotspot while the app is in the background.
 *
 * Every 20 s it checks the portal. When the phone has just joined it offers a
 * pass; while a pass is active it refreshes the ongoing notification with the
 * live time/data left and warns at 80% / 95% data and 10 / 2 minutes.
 *
 * The watcher only reads public portal endpoints. It never pays for anything.
 */
class WifiWatchService : Service() {
    companion object {
        private const val PREFS = "annan_wifi"
        private const val KEY_ENABLED = "watch_enabled"
        private const val KEY_PORTAL = "portal_url"
        private const val DEFAULT_PORTAL = "http://192.168.137.1:8080"
        private const val DEFAULT_SSID = "ANNAN-WiFi"
        private const val FGS_ID = 41
        private const val NOTIFY_JOIN = 11
        private const val NOTIFY_DATA_80 = 12
        private const val NOTIFY_DATA_95 = 13
        private const val NOTIFY_TIME_10 = 14
        private const val NOTIFY_TIME_2 = 15
        private const val NOTIFY_ENDED = 16
        private const val SERVE_SECONDS = 20L
        private const val POLL_MS = 60_000L
        const val EXTRA_ENABLED = "watch_enabled"

        fun isEnabled(ctx: Context): Boolean =
            ctx.getSharedPreferences(PREFS, Context.MODE_PRIVATE).getBoolean(KEY_ENABLED, false)

        fun start(ctx: Context) {
            val intent = Intent(ctx, WifiWatchService::class.java)
                .putExtra(EXTRA_ENABLED, true)
            runCatching {
                if (Build.VERSION.SDK_INT >= 26) ctx.startForegroundService(intent)
                else ctx.startService(intent)
                // Recorded only after Android accepted the start; otherwise the
                // UI would claim monitoring is on while nothing is running.
                ctx.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
                    .edit().putBoolean(KEY_ENABLED, true).apply()
            }
        }

        fun stop(ctx: Context) {
            ctx.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
                .edit().putBoolean(KEY_ENABLED, false).apply()
            ctx.stopService(Intent(ctx, WifiWatchService::class.java))
        }
    }

    private lateinit var notifier: Notifier
    private lateinit var executor: ScheduledExecutorService
    private val busy = AtomicBoolean(false)
    private var lastReachable = false
    private var nextPollAt = 0L
    private var lastSessionId: String? = null
    private var lastStatus: String? = null

    private val prefs by lazy { getSharedPreferences(PREFS, MODE_PRIVATE) }

    override fun onCreate() {
        super.onCreate()
        notifier = Notifier(this)
        notifier.ensureChannels()

        val notification = notifier.foreground(
            Notifier.CH_WATCH,
            "Watching for $DEFAULT_SSID",
            "Open the app to connect or buy a pass",
        )
        if (Build.VERSION.SDK_INT >= 34) {
            startForeground(FGS_ID, notification, ServiceInfo.FOREGROUND_SERVICE_TYPE_SPECIAL_USE)
        } else {
            startForeground(FGS_ID, notification)
        }

        executor = Executors.newSingleThreadScheduledExecutor { r ->
            Thread(r, "annan-wifi-watch").apply { isDaemon = true }
        }
        executor.scheduleWithFixedDelay({ tick() }, 0, SERVE_SECONDS, TimeUnit.SECONDS)
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        val enabled = intent?.getBooleanExtra(EXTRA_ENABLED, isEnabled(this)) ?: isEnabled(this)
        if (!enabled) {
            stopSelf()
            return START_NOT_STICKY
        }
        return START_STICKY
    }

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onDestroy() {
        runCatching { executor.shutdownNow() }
        runCatching { stopForeground(true) }
        super.onDestroy()
    }

    private fun tick() {
        if (!busy.compareAndSet(false, true)) return
        try {
            val base = prefs.getString(KEY_PORTAL, DEFAULT_PORTAL) ?: DEFAULT_PORTAL
            val reachable = probe("$base/api/ping")

            if (reachable != lastReachable) {
                lastReachable = reachable
                if (reachable) {
                    onJoined(base)
                } else {
                    notifier.updateForeground(
                        FGS_ID, Notifier.CH_WATCH,
                        "Watching for $DEFAULT_SSID",
                        "Waiting for the hotspot",
                    )
                }
            }

            if (reachable) {
                val now = System.currentTimeMillis()
                if (now >= nextPollAt) {
                    nextPollAt = now + POLL_MS
                    poll(base)
                }
            }
        } finally {
            busy.set(false)
        }
    }

    private fun onJoined(base: String) {
        val session = fetchSession(base)
        if (session == null) {
            notifyBuyPass()
            return
        }
        val status = session.optString("status")
        val seconds = session.optInt("seconds_left", 0)
        if (status == "active" && seconds > 0) {
            notifier.updateForeground(
                FGS_ID, Notifier.CH_WATCH,
                "Online \u00b7 ${fmtLeft(seconds)} left",
                "${fmtData(session.optDouble("data_left_mb", 0.0))} left \u00b7 ${session.optString("plan")}",
            )
        } else if (status == "pending") {
            notifier.updateForeground(
                FGS_ID, Notifier.CH_WATCH,
                "Waiting for M-Pesa",
                "Confirm the payment request on your phone",
            )
        } else {
            notifyBuyPass()
        }
    }

    private fun poll(base: String) {
        val session = fetchSession(base)
        if (session == null) {
            lastSessionId = null
            lastStatus = null
            notifier.updateForeground(
                FGS_ID, Notifier.CH_WATCH,
                "Watching for $DEFAULT_SSID",
                "No active pass",
            )
            return
        }

        val id = session.optString("id")
        val status = session.optString("status")
        if (id != lastSessionId) {
            lastSessionId = id
            lastStatus = null
        }

        val seconds = session.optInt("seconds_left", 0)
        val percent = session.optInt("percent_used", 0)
        val used = session.optDouble("mb_used", 0.0)
        val total = session.optDouble("data_mb", 0.0)
        val left = session.optDouble("data_left_mb", 0.0)
        val plan = session.optString("plan")

        when {
            status == "active" && seconds > 0 -> {
                if (percent >= 80) {
                    once(id, "data80") {
                        notifier.show(
                            NOTIFY_DATA_80, Notifier.CH_ALERTS,
                            "80% of your data is used",
                            "$plan: ${fmtData(used)} of ${fmtData(total)}. ${fmtData(left)} left.",
                        )
                    }
                }
                if (percent >= 95) {
                    once(id, "data95") {
                        notifier.show(
                            NOTIFY_DATA_95, Notifier.CH_ALERTS,
                            "Almost out of data",
                            "Only ${fmtData(left)} left on your $plan pass. Buy another to stay online.",
                        )
                    }
                }
                if (seconds in 1..600) {
                    once(id, "time10") {
                        notifier.show(
                            NOTIFY_TIME_10, Notifier.CH_ALERTS,
                            "10 minutes left",
                            "Your $plan pass expires in ${fmtLeft(seconds)}. Buy another to stay online.",
                        )
                    }
                }
                if (seconds in 1..120) {
                    once(id, "time2") {
                        notifier.show(
                            NOTIFY_TIME_2, Notifier.CH_ALERTS,
                            "2 minutes left",
                            "Your $plan pass is about to expire.",
                        )
                    }
                }
                notifier.updateForeground(
                    FGS_ID, Notifier.CH_WATCH,
                    "Online \u00b7 ${fmtLeft(seconds)} left",
                    "${fmtData(left)} left \u00b7 $percent% used",
                )
            }

            status == "pending" -> {
                notifier.updateForeground(
                    FGS_ID, Notifier.CH_WATCH,
                    "Waiting for M-Pesa",
                    "Confirm the payment request on your phone",
                )
            }

            else -> {
                if (lastStatus == "active") {
                    once(id, "ended") {
                        notifier.show(
                            NOTIFY_ENDED, Notifier.CH_ALERTS,
                            "Your pass ended",
                            "Buy another pass to get back online.",
                        )
                    }
                }
                notifier.updateForeground(
                    FGS_ID, Notifier.CH_WATCH,
                    "Watching for $DEFAULT_SSID",
                    "No active pass",
                )
            }
        }
        lastStatus = status
    }

    private fun notifyBuyPass() {
        notifier.show(
            NOTIFY_JOIN, Notifier.CH_WIFI,
            "Buy a Wi-Fi pass to browse",
            "You are on $DEFAULT_SSID. Tap to choose a plan and get online.",
        )
    }

    private fun once(sessionId: String, key: String, block: () -> Unit) {
        if (sessionId.isEmpty()) return
        val prefKey = "warned_${sessionId}_$key"
        if (prefs.getBoolean(prefKey, false)) return
        prefs.edit().putBoolean(prefKey, true).apply()
        block()
    }

    private fun fetchSession(base: String): JSONObject? {
        val body = get("$base/api/me") ?: return null
        return try {
            val root = JSONObject(body)
            if (!root.optBoolean("ok", false)) null else root.optJSONObject("session")
        } catch (_: Exception) {
            null
        }
    }

    private fun probe(url: String): Boolean = get(url, 1800) != null

    private fun get(url: String, timeoutMs: Int = 3500): String? {
        return try {
            val conn = URL(url).openConnection() as HttpURLConnection
            conn.connectTimeout = timeoutMs
            conn.readTimeout = timeoutMs
            conn.requestMethod = "GET"
            conn.setRequestProperty("Accept", "application/json")
            val code = conn.responseCode
            val text = conn.inputStream?.bufferedReader()?.use { it.readText() }
            conn.disconnect()
            if (code == 200) text else null
        } catch (_: Exception) {
            null
        }
    }

    private fun fmtLeft(seconds: Int): String {
        if (seconds <= 0) return "0m"
        val days = seconds / 86400
        val hours = (seconds % 86400) / 3600
        val minutes = (seconds % 3600) / 60
        return when {
            days > 0 -> "${days}d ${hours}h"
            hours > 0 -> "${hours}h ${minutes}m"
            minutes > 0 -> "${minutes}m"
            else -> "${seconds}s"
        }
    }

    private fun fmtData(mb: Double): String =
        if (mb >= 1024) String.format("%.1f GB", mb / 1024) else "${mb.toInt()} MB"
}
