package com.example.melodysky

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.SharedPreferences
import android.net.Uri
import android.os.Handler
import android.os.Looper
import android.os.Process
import android.os.SystemClock
import android.view.KeyEvent
import android.view.View
import android.widget.RemoteViews
import androidx.core.content.FileProvider
import com.ryanheise.audioservice.MediaButtonReceiver
import es.antonborri.home_widget.HomeWidgetLaunchIntent
import es.antonborri.home_widget.HomeWidgetProvider
import java.io.File

/** Lets the launcher open the record's label. */
class WidgetFiles : FileProvider()

/**
 * The record and arm of every widget on screen. RemoteViews cannot animate, so
 * the arm is moved by a few quick updates and the record is a ViewFlipper.
 */
private object Turntables {
    private const val FRAMES = 24
    private const val FRAME_MS = 75L
    private const val ARM_MS = 90L
    private val arms = intArrayOf(
        R.drawable.widget_arm_rest,
        R.drawable.widget_arm_lift1,
        R.drawable.widget_arm_lift2,
        R.drawable.widget_arm_on,
    )

    private class Shown(var playing: Boolean) {
        var frame = 0
        var since = SystemClock.elapsedRealtime()

        /** Where the flipper has got to, so it goes on from there. */
        fun frameNow(): Int =
            if (!playing) frame
            else ((frame + (SystemClock.elapsedRealtime() - since) / FRAME_MS) % FRAMES).toInt()
    }

    // Empty in a new process, so it starts with the final picture, unmoved.
    private val shown = HashMap<Int, Shown>()
    private val handler = Handler(Looper.getMainLooper())

    fun draw(
        manager: AppWidgetManager,
        id: Int,
        playing: Boolean,
        empty: () -> RemoteViews,
        full: (playing: Boolean, arm: Int, frame: Int) -> RemoteViews,
    ) {
        val state = shown[id]
        if (state == null) {
            shown[id] = Shown(playing)
            manager.updateAppWidget(id, full(playing, arms[if (playing) 3 else 0], 0))
            return
        }
        handler.removeCallbacksAndMessages(state)
        fun finish() {
            state.frame = state.frameNow()
            state.since = SystemClock.elapsedRealtime()
            state.playing = playing
            manager.updateAppWidget(id, full(playing, arms[if (playing) 3 else 0], state.frame))
        }
        // The arm is already there: only the song or what is next changed.
        if (state.playing == playing) return finish()

        // shortcut: the steps live in this process; if it dies in these 180 ms
        // the next update shows the final picture anyway.
        fun step(arm: Int) = empty().let {
            it.setImageViewResource(R.id.widget_arm, arm)
            manager.partiallyUpdateAppWidget(id, it)
        }
        val way = if (playing) listOf(arms[1], arms[2]) else listOf(arms[2], arms[1])
        val now = SystemClock.uptimeMillis()
        step(way[0])
        handler.postAtTime({ step(way[1]) }, state, now + ARM_MS)
        handler.postAtTime({ finish() }, state, now + 2 * ARM_MS)
    }

    fun forget(id: Int) {
        shown.remove(id)?.let { handler.removeCallbacksAndMessages(it) }
    }
}

/** Draws one size of the home screen widget from what the app saved. */
abstract class MelodyWidget(private val layout: Int) : HomeWidgetProvider() {
    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
        widgetData: SharedPreferences,
    ) {
        // After a restart nothing is playing, whatever was saved before it.
        val playing = widgetData.getBoolean("playing", false) &&
            widgetData.getInt("pid", 0) == Process.myPid()
        val label = label(context, widgetData.getString("label", null))
        for (id in appWidgetIds) {
            Turntables.draw(
                appWidgetManager,
                id,
                playing,
                empty = { RemoteViews(context.packageName, layout) },
                full = { turning, arm, frame ->
                    views(context, widgetData, turning).also {
                        it.setImageViewResource(R.id.widget_arm, arm)
                        record(context, it, label, turning, frame)
                    }
                },
            )
        }
    }

    override fun onDeleted(context: Context, appWidgetIds: IntArray) {
        appWidgetIds.forEach(Turntables::forget)
    }

    /** The label's address, readable by whichever launcher is in use. */
    private fun label(context: Context, path: String?): Uri? {
        val file = path?.let(::File)?.takeIf { it.exists() } ?: return null
        val uri = FileProvider.getUriForFile(context, "${context.packageName}.widgets", file)
        val home = Intent(Intent.ACTION_MAIN).addCategory(Intent.CATEGORY_HOME)
        for (launcher in context.packageManager.queryIntentActivities(home, 0)) {
            context.grantUriPermission(
                launcher.activityInfo.packageName,
                uri,
                Intent.FLAG_GRANT_READ_URI_PERMISSION,
            )
        }
        return uri
    }

    /** Puts in a turning or a still record, starting at [frame]. */
    private fun record(
        context: Context,
        views: RemoteViews,
        label: Uri?,
        playing: Boolean,
        frame: Int,
    ) {
        val record = RemoteViews(
            context.packageName,
            if (playing) R.layout.widget_spinning else R.layout.widget_still,
        )
        if (label != null) {
            for (i in 0 until 24) {
                val id = context.resources.getIdentifier("widget_frame$i", "id", context.packageName)
                record.setImageViewUri(id, label)
            }
        }
        record.setDisplayedChild(R.id.widget_flipper, frame)
        views.removeAllViews(R.id.widget_label)
        views.addView(R.id.widget_label, record)
    }

    private fun views(context: Context, data: SharedPreferences, playing: Boolean): RemoteViews {
        val views = RemoteViews(context.packageName, layout)
        val title = data.getString("title", null)

        val open = open(context, if (title == null) "shuffle" else "player")
        views.setOnClickPendingIntent(R.id.widget_root, open)
        views.setOnClickPendingIntent(R.id.widget_record, open)
        views.setImageViewResource(
            R.id.widget_play,
            if (playing) R.drawable.ic_widget_pause else R.drawable.ic_widget_play,
        )
        // The buttons go to audio_service, like those of a headset.
        views.setOnClickPendingIntent(
            R.id.widget_play,
            if (title == null) open else button(context, KeyEvent.KEYCODE_MEDIA_PLAY_PAUSE),
        )
        if (layout == R.layout.widget_small) return views

        views.setTextViewText(R.id.widget_title, title ?: "Tap to play your music")
        views.setTextViewText(R.id.widget_artist, data.getString("artist", null) ?: "")
        views.setOnClickPendingIntent(R.id.widget_texts, open)
        views.setOnClickPendingIntent(
            R.id.widget_previous,
            button(context, KeyEvent.KEYCODE_MEDIA_PREVIOUS),
        )
        views.setOnClickPendingIntent(R.id.widget_next, button(context, KeyEvent.KEYCODE_MEDIA_NEXT))
        if (layout != R.layout.widget_large) return views

        for ((index, row) in listOf(R.id.widget_next0, R.id.widget_next1).withIndex()) {
            val next = data.getString("next$index", null)
            views.setTextViewText(row, next ?: "")
            views.setViewVisibility(row, if (next == null) View.GONE else View.VISIBLE)
            views.setOnClickPendingIntent(row, open(context, "queue/$index"))
        }
        views.setViewVisibility(
            R.id.widget_up_next,
            if (data.getString("next0", null) == null) View.GONE else View.VISIBLE,
        )
        return views
    }

    private fun open(context: Context, target: String): PendingIntent =
        HomeWidgetLaunchIntent.getActivity(
            context,
            MainActivity::class.java,
            Uri.parse("melodysky://$target"),
        )

    private fun button(context: Context, key: Int): PendingIntent {
        val intent = Intent(Intent.ACTION_MEDIA_BUTTON)
            .setComponent(ComponentName(context, MediaButtonReceiver::class.java))
            .putExtra(Intent.EXTRA_KEY_EVENT, KeyEvent(KeyEvent.ACTION_DOWN, key))
        return PendingIntent.getBroadcast(
            context,
            key,
            intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
    }
}

class SmallWidget : MelodyWidget(R.layout.widget_small)

class MediumWidget : MelodyWidget(R.layout.widget_medium)

class LargeWidget : MelodyWidget(R.layout.widget_large)
