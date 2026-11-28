package com.example.quran_app

import android.content.Context
import android.media.AudioAttributes
import android.media.AudioManager
import android.media.AudioPlaybackConfiguration
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.os.SystemClock
import android.util.Log
import io.flutter.plugin.common.MethodChannel

/**
 * Tells Dart when a phone call rings or is under way, and when it ends — see
 * lib/core/platform/phone_call_state.dart. Needs no permission, and so no
 * prompt: it reads only Android's own audio state, never the phone's.
 *
 * Audio focus alone is not enough: Samsung's phone app takes no focus while a
 * call rings, so recitation played on over the ringtone. A call shows itself
 * two ways, both readable by any app:
 *  - the audio *mode* (in call, in communication, ringtone), and
 *  - a player running with a ringtone or voice-call usage (the ringtone).
 * Either one means "a call" until both have been gone for a moment — the
 * ringtone stops and the call's mode starts a beat apart when it is answered.
 *
 * Lives as long as the process; the channel is re-attached whenever a new
 * activity configures the engine.
 */
object CallStateMonitor {
    const val CHANNEL = "app.quran_app/call_state"
    private const val TAG = "CallStateMonitor"

    /** How long both signals must be gone before the call counts as ended. */
    private const val QUIET_MS = 1500L
    private const val POLL_MS = 500L

    private val main = Handler(Looper.getMainLooper())
    private var channel: MethodChannel? = null
    private var audio: AudioManager? = null
    private var started = false
    private var state = "idle"
    private var quietSince = 0L

    private val poll = object : Runnable {
        override fun run() {
            evaluate()
            // Polled only while a call is believed to be under way: nothing
            // else would notice a call ending with no playback change.
            if (state != "idle") main.postDelayed(this, POLL_MS)
        }
    }

    fun attach(context: Context, channel: MethodChannel) {
        this.channel = channel
        channel.setMethodCallHandler { call, result ->
            when (call.method) {
                "current" -> result.success(state)
                else -> result.notImplemented()
            }
        }
        start(context.applicationContext)
        main.post { evaluate() }
    }

    private fun start(context: Context) {
        if (started) return
        val manager = context.getSystemService(Context.AUDIO_SERVICE) as? AudioManager ?: return
        audio = manager
        started = true
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            manager.registerAudioPlaybackCallback(
                object : AudioManager.AudioPlaybackCallback() {
                    override fun onPlaybackConfigChanged(configs: MutableList<AudioPlaybackConfiguration>) =
                        evaluate()
                },
                main,
            )
        }
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            manager.addOnModeChangedListener(context.mainExecutor) { evaluate() }
        }
    }

    private fun callMode(manager: AudioManager): Boolean = when (manager.mode) {
        AudioManager.MODE_RINGTONE,
        AudioManager.MODE_IN_CALL,
        AudioManager.MODE_IN_COMMUNICATION -> true
        else -> false
    }

    private fun ringing(manager: AudioManager): Boolean {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return false
        return manager.activePlaybackConfigurations.any {
            when (it.audioAttributes.usage) {
                AudioAttributes.USAGE_NOTIFICATION_RINGTONE,
                AudioAttributes.USAGE_VOICE_COMMUNICATION,
                AudioAttributes.USAGE_VOICE_COMMUNICATION_SIGNALLING -> true
                else -> false
            }
        }
    }

    private fun evaluate() {
        val manager = audio ?: return
        val next = when {
            callMode(manager) -> "offhook"
            ringing(manager) -> "ringing"
            else -> null
        }
        if (next != null) {
            quietSince = 0L
            val wasIdle = state == "idle"
            report(next)
            if (wasIdle) main.postDelayed(poll, POLL_MS)
            return
        }
        if (state == "idle") return
        val now = SystemClock.elapsedRealtime()
        if (quietSince == 0L) quietSince = now
        if (now - quietSince >= QUIET_MS) {
            quietSince = 0L
            report("idle")
        }
    }

    private fun report(next: String) {
        if (next == state) return
        val wasIdle = state == "idle"
        state = next
        Log.d(TAG, "call state -> $next")
        // Ringing turning into a call is still the one call: only its start
        // and its end are told to Dart.
        if (wasIdle || next == "idle") channel?.invokeMethod("onCallState", next)
    }
}
