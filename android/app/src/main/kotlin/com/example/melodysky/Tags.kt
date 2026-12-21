package com.example.melodysky

import android.Manifest
import android.app.Activity
import android.content.ContentUris
import android.content.Intent
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.media.MediaScannerConnection
import android.net.Uri
import android.os.Build
import android.provider.MediaStore
import com.kyant.taglib.Picture
import com.kyant.taglib.TagLib
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.ByteArrayOutputStream
import java.io.File
import java.io.IOException
import java.util.concurrent.CountDownLatch
import java.util.concurrent.Executors
import java.util.concurrent.TimeUnit

/** Reads and writes the tags inside music files with TagLib, which keeps
 *  every tag it is not asked to change. */
class Tags(private val activity: MainActivity) : MethodChannel.MethodCallHandler {
    private var pending: MethodChannel.Result? = null

    // One file at a time, so two writes never touch the same one.
    private val worker = Executors.newSingleThreadExecutor()

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "requestAccess" -> requestAccess(call.arguments<List<String>>()!!, result)
            "read" -> run(result) { read(call.arguments as String) }
            "write" -> run(result) {
                write(
                    call.argument<String>("id")!!,
                    call.argument<String>("path")!!,
                    call.argument<Map<String, List<String>>>("fields")!!,
                    call.argument<ByteArray>("art"),
                )
            }
            "pickImage" -> pickImage(result)
            "folderImages" -> folderImages(call.arguments as String, result)
            "image" -> run(result) { resized(imageUri((call.arguments as String).toLong())) }
            else -> result.notImplemented()
        }
    }

    private fun run(result: MethodChannel.Result, work: () -> Any?) {
        worker.execute {
            try {
                val value = work()
                activity.runOnUiThread { result.success(value) }
            } catch (e: Exception) {
                activity.runOnUiThread { result.error("tags", e.message, null) }
            }
        }
    }

    private fun songUri(id: String): Uri =
        ContentUris.withAppendedId(MediaStore.Audio.Media.EXTERNAL_CONTENT_URI, id.toLong())

    private fun imageUri(id: Long): Uri =
        ContentUris.withAppendedId(MediaStore.Images.Media.EXTERNAL_CONTENT_URI, id)

    // Android 11 and later ask about these very files; older ones once for all.
    private fun requestAccess(ids: List<String>, result: MethodChannel.Result) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.R) {
            activity.request(
                result,
                Manifest.permission.READ_EXTERNAL_STORAGE,
                Manifest.permission.WRITE_EXTERNAL_STORAGE,
            )
            return
        }
        if (pending != null) return result.success(false)
        try {
            val ask = MediaStore.createWriteRequest(activity.contentResolver, ids.map(::songUri))
            pending = result
            activity.startIntentSenderForResult(ask.intentSender, WRITE_REQUEST, null, 0, 0, 0)
        } catch (e: Exception) {
            pending = null
            result.error("tags", e.message, null)
        }
    }

    private fun pickImage(result: MethodChannel.Result) {
        if (pending != null) return result.success(null)
        pending = result
        val pick = Intent(Intent.ACTION_GET_CONTENT)
            .setType("image/*")
            .addCategory(Intent.CATEGORY_OPENABLE)
        try {
            activity.startActivityForResult(pick, PICK_REQUEST)
        } catch (e: Exception) {
            pending = null
            result.error("tags", e.message, null)
        }
    }

    fun onActivityResult(request: Int, code: Int, data: Intent?) {
        if (request != WRITE_REQUEST && request != PICK_REQUEST) return
        val result = pending ?: return
        pending = null
        if (request == WRITE_REQUEST) return result.success(code == Activity.RESULT_OK)
        val uri = data?.data
        if (uri == null) result.success(null) else run(result) { resized(uri) }
    }

    private fun open(uri: Uri, mode: String) =
        activity.contentResolver.openFileDescriptor(uri, mode)
            ?: throw IOException("The file cannot be opened")

    private fun front(pictures: Array<Picture>): Picture? =
        pictures.firstOrNull { it.pictureType == FRONT } ?: pictures.firstOrNull()

    private fun read(id: String): Map<String, Any?> = open(songUri(id), "r").use { file ->
        val metadata = TagLib.getMetadata(file.dup().detachFd(), true)
            ?: throw IOException("The tags cannot be read")
        mapOf(
            "fields" to metadata.propertyMap.mapValues { it.value.toList() },
            "art" to front(metadata.pictures)?.data,
        )
    }

    /**
     * Changes [fields] (an empty list removes one) and, unless [art] is null,
     * the cover (empty removes it). A failed write puts the old file back.
     */
    private fun write(
        id: String,
        path: String,
        fields: Map<String, List<String>>,
        art: ByteArray?,
    ) {
        val uri = songUri(id)
        val resolver = activity.contentResolver
        // shortcut: if the app is killed mid-write the copy stays in the cache
        // unused; restore it at launch if that is ever seen.
        val backup = File(activity.cacheDir, "tag-backup")
        resolver.openInputStream(uri)!!.use { from -> backup.outputStream().use { from.copyTo(it) } }
        try {
            open(uri, "rw").use { file ->
                val old = TagLib.getMetadata(file.dup().detachFd(), art != null)
                    ?: throw IOException("The tags cannot be read")
                if (fields.isNotEmpty()) {
                    val map = old.propertyMap
                    for ((name, values) in fields) {
                        if (values.isEmpty()) map.remove(name) else map[name] = values.toTypedArray()
                    }
                    check(TagLib.savePropertyMap(file.dup().detachFd(), map)) { "Not saved" }
                }
                if (art != null) {
                    // Back covers and the like stay.
                    val replaced = front(old.pictures)
                    val kept = old.pictures.filter { it !== replaced && it.pictureType != FRONT }
                    val pictures =
                        if (art.isEmpty()) kept
                        else listOf(Picture(art, "", FRONT, mimeType(art))) + kept
                    check(TagLib.savePictures(file.dup().detachFd(), pictures.toTypedArray())) {
                        "Cover not saved"
                    }
                }
            }
        } catch (e: Exception) {
            resolver.openOutputStream(uri, "wt")!!.use { to -> backup.inputStream().use { it.copyTo(to) } }
            throw e
        } finally {
            backup.delete()
        }
        // Waits, so the library scan that follows sees the new tags.
        val scanned = CountDownLatch(1)
        MediaScannerConnection.scanFile(activity, arrayOf(path), null) { _, _ -> scanned.countDown() }
        scanned.await(10, TimeUnit.SECONDS)
    }

    private fun mimeType(data: ByteArray): String =
        if (data.size > 1 && data[0] == 0x89.toByte() && data[1] == 'P'.code.toByte()) "image/png"
        else "image/jpeg"

    /** A JPEG no larger than 1000 px, so covers do not swell the files. */
    private fun resized(uri: Uri): ByteArray {
        fun open() = activity.contentResolver.openInputStream(uri)
            ?: throw IOException("The picture cannot be opened")
        val bounds = BitmapFactory.Options().apply { inJustDecodeBounds = true }
        open().use { BitmapFactory.decodeStream(it, null, bounds) }
        var sample = 1
        while (maxOf(bounds.outWidth, bounds.outHeight) / sample > 2000) sample *= 2
        val options = BitmapFactory.Options().apply { inSampleSize = sample }
        var bitmap = open().use { BitmapFactory.decodeStream(it, null, options) }
            ?: throw IOException("Not a picture")
        val longest = maxOf(bitmap.width, bitmap.height)
        if (longest > 1000) {
            bitmap = Bitmap.createScaledBitmap(
                bitmap, bitmap.width * 1000 / longest, bitmap.height * 1000 / longest, true,
            )
        }
        return ByteArrayOutputStream().also { bitmap.compress(Bitmap.CompressFormat.JPEG, 90, it) }
            .toByteArray()
    }

    /** File name to media id of the pictures directly in [folder]. */
    private fun folderImages(folder: String, result: MethodChannel.Result) {
        val permission =
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                Manifest.permission.READ_MEDIA_IMAGES
            } else {
                Manifest.permission.READ_EXTERNAL_STORAGE
            }
        activity.request(permissionResult(result) {
            run(result) {
                val found = mutableMapOf<String, String>()
                activity.contentResolver.query(
                    MediaStore.Images.Media.EXTERNAL_CONTENT_URI,
                    arrayOf(MediaStore.Images.Media._ID, MediaStore.Images.Media.DATA),
                    "${MediaStore.Images.Media.DATA} LIKE ?",
                    arrayOf("$folder/%"),
                    null,
                )?.use { cursor ->
                    while (cursor.moveToNext()) {
                        val file = File(cursor.getString(1) ?: continue)
                        if (file.parent == folder) found[file.name] = cursor.getLong(0).toString()
                    }
                }
                found
            }
        }, permission)
    }

    // Runs [then] when the permission is given; answers null when it is not.
    private fun permissionResult(result: MethodChannel.Result, then: () -> Unit) =
        object : MethodChannel.Result {
            override fun success(granted: Any?) =
                if (granted == true) then() else result.success(null)
            override fun error(code: String, message: String?, details: Any?) =
                result.error(code, message, details)
            override fun notImplemented() = result.notImplemented()
        }

    private companion object {
        const val WRITE_REQUEST = 4202
        const val PICK_REQUEST = 4203
        const val FRONT = "Front Cover"
    }
}
