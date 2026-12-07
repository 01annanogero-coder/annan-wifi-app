package com.annan.wifi

import android.Manifest
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.os.Build

/** Notification channels and builders shared by the app and the watcher. */
class Notifier(private val ctx: Context) {
    companion object {
        const val CH_WIFI = "wifi_join"
        const val CH_ALERTS = "usage_alerts"
        const val CH_WATCH = "watch_status"
        const val CH_UPDATES = "updates"
    }

    private val nm = ctx.getSystemService(NotificationManager::class.java)

    fun ensureChannels() {
        if (Build.VERSION.SDK_INT < 26) return
        nm.createNotificationChannel(
            NotificationChannel(CH_WIFI, "Wi-Fi and passes", NotificationManager.IMPORTANCE_HIGH).apply {
                description = "When you join the hotspot and when a pass is ready"
            }
        )
        nm.createNotificationChannel(
            NotificationChannel(CH_ALERTS, "Usage and expiry alerts", NotificationManager.IMPORTANCE_HIGH).apply {
                description = "Warnings before data or time runs out"
            }
        )
        nm.createNotificationChannel(
            NotificationChannel(CH_WATCH, "Background monitor", NotificationManager.IMPORTANCE_LOW).apply {
                description = "Ongoing status of the hotspot watcher"
                setShowBadge(false)
            }
        )
        nm.createNotificationChannel(
            NotificationChannel(CH_UPDATES, "App updates", NotificationManager.IMPORTANCE_DEFAULT).apply {
                description = "New versions downloaded from GitHub"
            }
        )
    }

    fun allowed(): Boolean = Build.VERSION.SDK_INT < 33 ||
        ctx.checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) == PackageManager.PERMISSION_GRANTED

    fun show(id: Int, channel: String, title: String, body: String) {
        if (!allowed()) return
        runCatching { nm.notify(id, builder(channel, title, body, ongoing = false).build()) }
    }

    fun foreground(channel: String, title: String, body: String): Notification =
        builder(channel, title, body, ongoing = true).build()

    fun updateForeground(id: Int, channel: String, title: String, body: String) {
        runCatching { nm.notify(id, foreground(channel, title, body)) }
    }

    private fun builder(
        channel: String,
        title: String,
        body: String,
        ongoing: Boolean,
    ): Notification.Builder {
        val builder = if (Build.VERSION.SDK_INT >= 26) {
            Notification.Builder(ctx, channel)
        } else {
            @Suppress("DEPRECATION")
            Notification.Builder(ctx).setPriority(Notification.PRIORITY_HIGH)
        }
        val intent = Intent(ctx, MainActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_NEW_TASK
            putExtra(MainActivity.EXTRA_ACTION, "openPortal")
        }
        val content = PendingIntent.getActivity(
            ctx,
            0,
            intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
        return builder
            .setSmallIcon(R.drawable.ic_notification)
            .setContentTitle(title)
            .setContentText(body)
            .setStyle(Notification.BigTextStyle().bigText(body))
            .setContentIntent(content)
            .setOngoing(ongoing)
            .setAutoCancel(!ongoing)
    }
}
