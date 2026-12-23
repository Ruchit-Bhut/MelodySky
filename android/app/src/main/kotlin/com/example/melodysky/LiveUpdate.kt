package com.example.melodysky

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.os.Build
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

/**
 * The status-bar chip (Android's "Dynamic Island", a live update on API 36+).
 * Android lists it in the drawer too, so it is kept to one quiet line: the
 * phone's media card above it has the buttons and the seek bar.
 */
class LiveUpdate(private val context: Context) : MethodChannel.MethodCallHandler {
    private val manager = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
    private val id = 4711
    private val channelId = "com.example.melodysky.live"

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        if (Build.VERSION.SDK_INT < 36) return result.success(false)
        when (call.method) {
            "update" -> result.success(show(call))
            "end" -> { manager.cancel(id); result.success(true) }
            else -> result.notImplemented()
        }
    }

    private fun show(call: MethodCall): Boolean {
        if (!manager.areNotificationsEnabled()) return false
        val playing = call.argument<Boolean>("playing") ?: false
        manager.createNotificationChannel(
            NotificationChannel(channelId, "Now playing chip", NotificationManager.IMPORTANCE_LOW)
        )
        val position = call.argument<Int>("positionMs") ?: 0
        val duration = call.argument<Int>("durationMs") ?: 0
        val open = PendingIntent.getActivity(
            context, 0, Intent(context, MainActivity::class.java),
            PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT
        )
        val builder = Notification.Builder(context, channelId)
            .setSmallIcon(if (playing) R.drawable.ic_live_play else R.drawable.ic_live_pause)
            .setContentTitle(call.argument<String>("title"))
            .setContentText(call.argument<String>("artist"))
            .setContentIntent(open)
            .setOngoing(true)
            .setOnlyAlertOnce(true)
            .setRequestPromotedOngoing(true)
            // Nothing could cancel it if Android kills the app, so Android does:
            // after the song should have ended, or ten quiet minutes.
            .setTimeoutAfter(if (playing) maxOf(duration - position, 0) + 60_000L else 600_000L)
        if (playing) {
            builder.setWhen(System.currentTimeMillis() - position).setUsesChronometer(true).setShowWhen(true)
        } else {
            builder.setShortCriticalText("Paused")
        }
        manager.notify(id, builder.build())
        return true
    }
}
