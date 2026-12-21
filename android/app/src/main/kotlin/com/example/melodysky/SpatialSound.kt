package com.example.melodysky

import android.content.Context
import android.content.Intent
import android.media.AudioManager
import android.media.audiofx.PresetReverb
import android.media.audiofx.Virtualizer
import android.provider.Settings
import io.flutter.embedding.engine.plugins.FlutterPlugin
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

/**
 * Widens the player's sound and adds a room to it. A plugin rather than part of
 * the activity, so the effects stay while music plays with the app closed.
 */
class SpatialSound : FlutterPlugin, MethodChannel.MethodCallHandler {
    private lateinit var context: Context
    private var channel: MethodChannel? = null
    private var virtualizer: Virtualizer? = null
    private var reverb: PresetReverb? = null

    // Kept here, so a new audio session gets them straight away.
    private var enabled = false
    private var strength: Short = 600
    private var preset = PresetReverb.PRESET_NONE

    override fun onAttachedToEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        context = binding.applicationContext
        channel = MethodChannel(binding.binaryMessenger, "melodysky/spatial")
            .also { it.setMethodCallHandler(this) }
    }

    override fun onDetachedFromEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        channel?.setMethodCallHandler(null)
        channel = null
        release()
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "isSupported" -> result.success(isSupported())
            "setSession" -> result.success(attach(call.arguments as Int?))
            "setSpatialEnabled" -> {
                enabled = call.arguments as Boolean
                apply()
                result.success(null)
            }
            "setSpatialStrength" -> {
                strength = (call.arguments as Int).coerceIn(0, 1000).toShort()
                apply()
                result.success(null)
            }
            "setReverbPreset" -> {
                preset = when (call.arguments as String) {
                    "smallRoom" -> PresetReverb.PRESET_SMALLROOM
                    "mediumRoom" -> PresetReverb.PRESET_MEDIUMROOM
                    "largeHall" -> PresetReverb.PRESET_LARGEHALL
                    "plate" -> PresetReverb.PRESET_PLATE
                    else -> PresetReverb.PRESET_NONE
                }
                apply()
                result.success(null)
            }
            "openSoundSettings" -> result.success(
                runCatching {
                    context.startActivity(
                        Intent(Settings.ACTION_SOUND_SETTINGS)
                            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                    )
                }.isSuccess
            )
            else -> result.notImplemented()
        }
    }

    // Asked before anything plays, so it tries a session of its own.
    private fun isSupported(): Boolean = runCatching {
        val audio = context.getSystemService(Context.AUDIO_SERVICE) as AudioManager
        val probe = Virtualizer(0, audio.generateAudioSessionId())
        try {
            probe.strengthSupported
        } finally {
            probe.release()
        }
    }.getOrDefault(false)

    /** False when the session's sound cannot be widened. */
    private fun attach(session: Int?): Boolean {
        release()
        if (session == null) return true
        virtualizer = runCatching { Virtualizer(0, session) }.getOrNull()
        // shortcut: a phone without reverb leaves the room choice silent; ask
        // AudioEffect.queryEffects and hide the choice if one turns up.
        reverb = runCatching { PresetReverb(0, session) }.getOrNull()
        apply()
        return virtualizer != null
    }

    // Effects are switched, never rebuilt, so the music does not break.
    private fun apply() {
        virtualizer?.let {
            runCatching {
                it.setStrength(strength)
                it.enabled = enabled
            }
        }
        reverb?.let {
            runCatching {
                val room = enabled && preset != PresetReverb.PRESET_NONE
                if (room) it.preset = preset
                it.enabled = room
            }
        }
    }

    private fun release() {
        runCatching { virtualizer?.release() }
        runCatching { reverb?.release() }
        virtualizer = null
        reverb = null
    }
}
