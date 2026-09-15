package com.example.quran_app

import android.view.KeyEvent
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.android.RenderMode
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    // The default SurfaceView-backed render mode swaps its buffer queue
    // directly with SurfaceFlinger, outside the normal view layout pass —
    // on a fast orientation change that leaves a frame where the surface is
    // already the new size but only partially repainted, showing stale
    // content cropped against a black (uninitialized) remainder. A
    // TextureView is composited through the normal view hierarchy instead,
    // so it always shows the last fully-rendered frame, scaled, rather than
    // a partially-repainted one.
    override fun getRenderMode(): RenderMode = RenderMode.texture

    // Bridges the hardware volume keys to Dart for the reader's "Volume key
    // navigation" preference — see
    // lib/core/platform/volume_key_channel.dart. Claimed only while that
    // preference is on and the reader is on screen; every other key event,
    // and a volume key while it is off, is handed to the system exactly as
    // it always was.
    private val volumeKeyChannelName = "app.quran_app/volume_keys"
    private var volumeKeyChannel: MethodChannel? = null
    private var volumeKeyNavigationEnabled = false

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
