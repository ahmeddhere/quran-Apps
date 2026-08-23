package com.example.quran_app

import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.android.RenderMode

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
}
