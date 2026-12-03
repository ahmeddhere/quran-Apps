package com.example.quran_app

import android.content.Intent
import android.os.Bundle
import android.view.KeyEvent
import android.view.WindowManager
import androidx.core.content.ContextCompat
import com.ryanheise.audioservice.AudioServiceActivity
import io.flutter.embedding.android.RenderMode
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

// AudioServiceActivity rather than FlutterActivity: it runs on the Flutter
// engine the media playback service keeps alive, so recitation and Tafsiir go
// on when this activity is closed or swiped out of Recents, and tapping the
// media notification brings this activity back onto that same running app —
// same page, same session — instead of starting a fresh one.
class MainActivity : AudioServiceActivity() {
    // The default SurfaceView. RenderMode.texture was used once, to hide a
    // one-frame glitch on a fast rotation, but with Impeller (which Flutter
    // now always uses on Android; the manifest's EnableImpeller=false is
    // ignored) the TextureView stopped showing new frames: during Tafsiir,
    // after opening the Sheikh list, the screen stayed on an old picture
    // for a minute or more while the app ran on underneath it, so taps
    // seemed dead. A rare rotation glitch is the lesser evil.
    override fun getRenderMode(): RenderMode = RenderMode.surface

    // The screen is held awake for as long as the app is in front — see
    // lib/core/utils/keep_screen_awake.dart, which keeps the same flag set
    // from Dart. Set here too so it is in place before the first frame, on
    // every activity instance, without waiting for Dart to start. A window
    // flag, not a WakeLock: it stops applying the moment this window is not
    // visible, so it never keeps a backgrounded app's device awake.
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        window.addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
        LaunchNightMode.sync(this)
    }

    // The theme may have been changed since onCreate; the next launch's first
    // screen is drawn before the app could say so.
    override fun onStop() {
        super.onStop()
        LaunchNightMode.sync(this)
    }

    // Bridges the hardware volume keys to Dart for the reader's "Volume key
    // navigation" preference — see
    // lib/core/platform/volume_key_channel.dart. Claimed only while that
    // preference is on and the reader is on screen; every other key event,
    // and a volume key while it is off, is handed to the system exactly as
    // it always was.
    private val volumeKeyChannelName = "app.quran_app/volume_keys"
    private var volumeKeyChannel: MethodChannel? = null
    private var volumeKeyNavigationEnabled = false

    // The key-up of a volume press that stopped an Aadhan.
    private var swallowVolumeKeyUp = false

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val channel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, volumeKeyChannelName)
        channel.setMethodCallHandler { call, result ->
            when (call.method) {
                "setEnabled" -> {
                    volumeKeyNavigationEnabled = call.arguments as? Boolean ?: false
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }
        volumeKeyChannel = channel

        // Ringing / in-call / idle for pausing and resuming audio around a
        // phone call — see CallStateMonitor.
        CallStateMonitor.attach(
            applicationContext,
            MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CallStateMonitor.CHANNEL),
        )

        // Tasbih goal cue — see lib/features/tasbih/presentation/tasbih_feedback.dart.
        // Drives the vibrator and a tone directly, because Flutter's
        // HapticFeedback / SystemSound follow the system "touch feedback" and
        // "touch sounds" settings, which many phones ship switched off.
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "app.quran_app/tasbih_feedback")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "vibrate" -> {
                        TasbihFeedback.vibrate(applicationContext)
                        result.success(null)
                    }
                    "beep" -> {
                        TasbihFeedback.beep()
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            }

        // Starts, updates and stops DownloadService — see
        // lib/core/platform/download_keep_alive.dart. Deliberately not cleared
        // in onDestroy: the engine outlives this activity, and downloads must
        // keep reporting after it is closed.
        val appContext = applicationContext
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "app.quran_app/downloads")
            .setMethodCallHandler { call, result ->
                val intent = Intent(appContext, DownloadService::class.java)
                when (call.method) {
                    "update" -> {
                        intent.putExtra(DownloadService.EXTRA_TITLE, call.argument<String>("title"))
                        intent.putExtra(DownloadService.EXTRA_TEXT, call.argument<String>("text"))
                        intent.putExtra(DownloadService.EXTRA_PROGRESS, call.argument<Int>("progress") ?: -1)
                        try {
                            ContextCompat.startForegroundService(appContext, intent)
                            result.success(true)
                        } catch (e: Exception) {
                            // Background start refused (Android 12+): the
                            // downloads still run, just without the guarantee.
                            result.success(false)
                        }
                    }
                    "stop" -> {
                        appContext.stopService(intent)
                        result.success(null)
                    }
                    "finished" -> {
                        DownloadService.notifyFinished(
                            appContext,
                            call.argument<String>("title") ?: "",
                            call.argument<String>("text") ?: "",
                        )
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            }
    }

    // Every MainActivity shares the one engine the media service keeps (see
    // above). When a second MainActivity opens — the app relaunched while a
    // permission dialog or another app's screen sat on top of the first —
    // it takes the engine and this one is "evicted": it can never draw
    // again. Left in the task, it surfaced again once the newer one closed,
    // showing only the last frame it drew (a frozen startup spinner) until
    // the app was killed. So an evicted screen closes itself.
    override fun detachFromFlutterEngine() {
        super.detachFromFlutterEngine()
        if (!isFinishing) finish()
    }

    override fun onDestroy() {
        volumeKeyChannel?.setMethodCallHandler(null)
        volumeKeyChannel = null
        super.onDestroy()
    }

    // dispatchKeyEvent, not onKeyDown/onKeyUp: it is the first place the
    // Activity sees the event, ahead of any view (including Flutter's own)
    // that might otherwise claim it first.
    override fun dispatchKeyEvent(event: KeyEvent): Boolean {
        val isVolumeKey =
            event.keyCode == KeyEvent.KEYCODE_VOLUME_UP ||
                event.keyCode == KeyEvent.KEYCODE_VOLUME_DOWN
        // A volume key first stops a prayer's Aadhan if one is playing —
        // that press then does nothing else (no page turn, no volume step),
        // and its key-up is swallowed with it. See PrayerAdhanStopper.
        if (isVolumeKey) {
            if (event.action == KeyEvent.ACTION_DOWN && event.repeatCount == 0 &&
                PrayerAdhanStopper.stopIfPlaying(this)
            ) {
                swallowVolumeKeyUp = true
                return true
            }
            if (event.action == KeyEvent.ACTION_UP && swallowVolumeKeyUp) {
                swallowVolumeKeyUp = false
                return true
            }
        }
        if (volumeKeyNavigationEnabled && isVolumeKey) {
            if (event.action == KeyEvent.ACTION_DOWN) {
                val direction = if (event.keyCode == KeyEvent.KEYCODE_VOLUME_UP) "up" else "down"
                volumeKeyChannel?.invokeMethod("onVolumeKey", direction)
            }
            // Consumed on both ACTION_DOWN and ACTION_UP — leaving the
            // key-up event to fall through would hand the system a lone
            // "key released" for a press it was never told started, which
            // Android reads as a stuck key.
            return true
        }
        return super.dispatchKeyEvent(event)
    }
}
