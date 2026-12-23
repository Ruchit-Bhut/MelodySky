package com.example.melodysky

import android.app.ActivityManager
import android.content.Context
import android.Manifest
import android.content.ContentUris
import android.content.ContentValues
import android.media.MediaScannerConnection
import android.os.Environment
import java.io.IOException
import java.util.concurrent.CountDownLatch
import java.util.concurrent.TimeUnit
import java.util.concurrent.Executors
import android.content.Intent
import android.content.pm.PackageManager
import android.hardware.Sensor
import android.hardware.SensorEvent
import android.hardware.SensorEventListener
import android.hardware.SensorManager
import android.os.SystemClock
import io.flutter.plugin.common.EventChannel
import android.net.ConnectivityManager
import android.net.NetworkCapabilities
import android.media.MediaMetadataRetriever
import android.net.Uri
import android.os.Build
import android.provider.MediaStore
import com.ryanheise.audioservice.AudioServiceActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File
import kotlin.concurrent.thread

class MainActivity : AudioServiceActivity() {
    private var pendingPermission: MethodChannel.Result? = null
    private val tags by lazy { Tags(this) }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        // Adding it again to the same engine does nothing.
        flutterEngine.plugins.add(SpatialSound())
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "melodysky/live")
            .setMethodCallHandler(LiveUpdate(applicationContext))
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "melodysky/tags")
            .setMethodCallHandler(tags)
        EventChannel(flutterEngine.dartExecutor.binaryMessenger, "melodysky/shake")
            .setStreamHandler(ShakeStream(applicationContext))
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "melodysky/library")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "requestPermission" -> requestAudioPermission(result)
                    "requestNotifications" ->
                        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                            request(result, Manifest.permission.POST_NOTIFICATIONS)
                        } else {
                            result.success(true)
                        }
                    "songs" -> inBackground(result) { songs() }
                    // What opened the app: a tap on a widget or on the player's
                    // notification skips the intro.
                    "launchSource" -> result.success(
                        when (intent?.action) {
                            "es.antonborri.home_widget.action.LAUNCH" -> "widget"
                            "com.ryanheise.audioservice.NOTIFICATION_CLICK" -> "notification"
                            else -> "normal"
                        }
                    )
                    "isLowRam" -> result.success(
                        (getSystemService(Context.ACTIVITY_SERVICE) as ActivityManager).isLowRamDevice
                    )
                    "isOnWifi" -> {
                        val network = getSystemService(Context.CONNECTIVITY_SERVICE) as ConnectivityManager
                        result.success(
                            network.getNetworkCapabilities(network.activeNetwork)
                                ?.hasTransport(NetworkCapabilities.TRANSPORT_WIFI) == true
                        )
                    }
                    "requestSaveAccess" -> requestSaveAccess(result)
                    "saveAudio" -> saveInBackground(result) {
                        saveAudio(
                            File(call.argument<String>("path")!!),
                            call.argument<String>("name")!!,
                            call.argument<String>("folder")!!,
                            call.argument<String>("mimeType")!!,
                        )
                    }
                    "artwork" -> inBackground(result) { artwork(call.arguments as String) }
                    else -> result.notImplemented()
                }
            }
    }

    private fun requestAudioPermission(result: MethodChannel.Result) {
        val permission =
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                Manifest.permission.READ_MEDIA_AUDIO
            } else {
                Manifest.permission.READ_EXTERNAL_STORAGE
            }
        request(result, permission)
    }

    // Android 10 and newer add their own files without asking.
    private fun requestSaveAccess(result: MethodChannel.Result) {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            result.success(true)
        } else {
            request(
                result,
                Manifest.permission.READ_EXTERNAL_STORAGE,
                Manifest.permission.WRITE_EXTERNAL_STORAGE,
            )
        }
    }

    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        tags.onActivityResult(requestCode, resultCode, data)
    }

    fun request(result: MethodChannel.Result, vararg permissions: String) {
        if (permissions.all { checkSelfPermission(it) == PackageManager.PERMISSION_GRANTED }) {
            result.success(true)
        } else if (pendingPermission != null) {
            result.success(false)
        } else {
            pendingPermission = result
            requestPermissions(arrayOf(*permissions), PERMISSION_REQUEST)
        }
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray,
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode != PERMISSION_REQUEST) return
        pendingPermission?.success(
            grantResults.isNotEmpty() &&
                grantResults.all { it == PackageManager.PERMISSION_GRANTED }
        )
        pendingPermission = null
    }

    private fun inBackground(result: MethodChannel.Result, work: () -> Any?) {
        thread {
            try {
                val value = work()
                runOnUiThread { result.success(value) }
            } catch (e: Exception) {
                runOnUiThread { result.error("library", e.message, null) }
            }
        }
    }

    // One at a time, so two files of one name cannot claim it together.
    private val saver = Executors.newSingleThreadExecutor()

    private fun saveInBackground(result: MethodChannel.Result, work: () -> Any?) {
        saver.execute {
            try {
                val value = work()
                runOnUiThread { result.success(value) }
            } catch (e: Exception) {
                runOnUiThread { result.error("save", e.message, null) }
            }
        }
    }

    /** Copies [source] into Music/MelodySky/[folder] under a name not in use. */
    private fun saveAudio(
        source: File,
        name: String,
        folder: String,
        mimeType: String,
    ): Map<String, String> {
        val relative = listOf(Environment.DIRECTORY_MUSIC, "MelodySky", folder)
            .filter { it.isNotEmpty() }
            .joinToString("/")
        @Suppress("DEPRECATION")
        val directory = File(Environment.getExternalStorageDirectory(), relative)
        val stem = name.substringBeforeLast('.')
        val extension = name.substringAfterLast('.')
        var free = name
        var number = 2
        while (File(directory, free).exists() || isListed(File(directory, free))) {
            free = "$stem (${number++}).$extension"
        }

        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.Q) {
            directory.mkdirs()
            val target = File(directory, free)
            try {
                source.copyTo(target)
            } catch (e: Exception) {
                target.delete()
                throw e
            }
            // Waits, so the library scan that follows finds the song.
            val scanned = CountDownLatch(1)
            MediaScannerConnection.scanFile(this, arrayOf(target.path), arrayOf(mimeType)) { _, _ ->
                scanned.countDown()
            }
            scanned.await(10, TimeUnit.SECONDS)
            return mapOf("name" to free, "folderPath" to directory.path)
        }

        val values = ContentValues().apply {
            put(MediaStore.MediaColumns.DISPLAY_NAME, free)
            put(MediaStore.MediaColumns.MIME_TYPE, mimeType)
            put(MediaStore.MediaColumns.RELATIVE_PATH, "$relative/")
            put(MediaStore.MediaColumns.IS_PENDING, 1)
        }
        val collection = MediaStore.Audio.Media.getContentUri(MediaStore.VOLUME_EXTERNAL_PRIMARY)
        val uri = contentResolver.insert(collection, values)
            ?: throw IOException("The system refused the file")
        try {
            contentResolver.openOutputStream(uri)!!.use { output ->
                source.inputStream().use { it.copyTo(output) }
            }
            // Publishing it also makes the system read its tags.
            val publish = ContentValues().apply { put(MediaStore.MediaColumns.IS_PENDING, 0) }
            contentResolver.update(uri, publish, null, null)
        } catch (e: Exception) {
            contentResolver.delete(uri, null, null)
            throw e
        }
        // The system may have changed the name to suit the type.
        val saved = contentResolver.query(
            uri, arrayOf(MediaStore.MediaColumns.DISPLAY_NAME), null, null, null
        )?.use { if (it.moveToFirst()) it.getString(0) else null }
        return mapOf("name" to (saved ?: free), "folderPath" to directory.path)
    }

    private fun isListed(file: File): Boolean = contentResolver.query(
        MediaStore.Audio.Media.EXTERNAL_CONTENT_URI,
        arrayOf(MediaStore.Audio.Media._ID),
        "${MediaStore.Audio.Media.DATA} = ?",
        arrayOf(file.path),
        null,
    )?.use { it.count > 0 } ?: false

    private fun songUri(id: Long): Uri =
        ContentUris.withAppendedId(MediaStore.Audio.Media.EXTERNAL_CONTENT_URI, id)

    private fun songs(): List<Map<String, Any?>> {
        val songs = mutableListOf<Map<String, Any?>>()
        val columns = mutableListOf(
            MediaStore.Audio.Media._ID,
            MediaStore.Audio.Media.TITLE,
            MediaStore.Audio.Media.ARTIST,
            MediaStore.Audio.Media.DURATION,
            MediaStore.Audio.Media.DATA,
            MediaStore.Audio.Media.ALBUM,
            MediaStore.Audio.Media.SIZE,
            MediaStore.Audio.Media.MIME_TYPE,
            MediaStore.Audio.Media.DATE_ADDED,
            MediaStore.Audio.Media.DATE_MODIFIED,
        )
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
            columns.add(MediaStore.Audio.Media.BITRATE)
        }
        contentResolver.query(
            MediaStore.Audio.Media.EXTERNAL_CONTENT_URI,
            columns.toTypedArray(),
            "${MediaStore.Audio.Media.IS_MUSIC} != 0",
            null,
            MediaStore.Audio.Media.TITLE,
        )?.use { cursor ->
            while (cursor.moveToNext()) {
                val id = cursor.getLong(0)
                val path = cursor.getString(4)
                songs.add(
                    mapOf(
                        "id" to id.toString(),
                        "title" to cursor.getString(1),
                        "artist" to cursor.getString(2)?.takeIf { it != MediaStore.UNKNOWN_STRING },
                        "durationMs" to cursor.getLong(3).toInt(),
                        "uri" to songUri(id).toString(),
                        "path" to path,
                        "folder" to path?.let { File(it).parent },
                        "album" to cursor.getString(5)?.takeIf { it != MediaStore.UNKNOWN_STRING },
                        "sizeBytes" to cursor.getLong(6).toInt(),
                        "mimeType" to cursor.getString(7),
                        "addedSeconds" to cursor.getLong(8).toInt(),
                        "modifiedSeconds" to cursor.getLong(9).toInt(),
                        "bitrate" to if (cursor.columnCount > 10 && !cursor.isNull(10)) cursor.getInt(10) else null,
                    )
                )
            }
        }
        return songs
    }

    private fun artwork(id: String): ByteArray? {
        val retriever = MediaMetadataRetriever()
        return try {
            retriever.setDataSource(this, songUri(id.toLong()))
            retriever.embeddedPicture
        } finally {
            retriever.release()
        }
    }

    private companion object {
        const val PERMISSION_REQUEST = 4201
    }
}

/** Sends an event for each hard shake, at most one every two seconds. */
private class ShakeStream(context: Context) : EventChannel.StreamHandler, SensorEventListener {
    private val manager = context.getSystemService(Context.SENSOR_SERVICE) as SensorManager
    private var sink: EventChannel.EventSink? = null
    private var last = 0L

    override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
        sink = events
        val sensor = manager.getDefaultSensor(Sensor.TYPE_ACCELEROMETER) ?: return
        manager.registerListener(this, sensor, SensorManager.SENSOR_DELAY_UI)
    }

    override fun onCancel(arguments: Any?) {
        manager.unregisterListener(this)
        sink = null
    }

    override fun onSensorChanged(event: SensorEvent) {
        val (x, y, z) = event.values
        val force = kotlin.math.sqrt(x * x + y * y + z * z) / SensorManager.GRAVITY_EARTH
        val now = SystemClock.elapsedRealtime()
        if (force > 2.7f && now - last > 2000) {
            last = now
            sink?.success(null)
        }
    }

    override fun onAccuracyChanged(sensor: Sensor?, accuracy: Int) {}
}
