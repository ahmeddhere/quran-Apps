package com.example.quran_app

import android.app.UiModeManager
import android.content.Context
import android.os.Build

// Makes the system's launch screen (the app icon on paper) wear the theme
// chosen in the app. Android draws it before any of the app runs, in the
// phone's own light or dark mode, so a dark app opened on cream paper. Android
// 12+ keeps a night mode per app and uses that instead; this sets it.
//
// The choice is read from where Dart saves it (SettingsRepositoryImpl's
// `theme_mode`), so launch waits on no channel and nothing in Dart has to know.
object LaunchNightMode {
    private var applied: Int? = null

    fun sync(context: Context) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.S) return
        val saved = context
            .getSharedPreferences("FlutterSharedPreferences", Context.MODE_PRIVATE)
            .getString("flutter.theme_mode", null)
        val mode = when (saved) {
            "dark" -> UiModeManager.MODE_NIGHT_YES
            // For an app, "auto" is: whatever the phone is in.
            "system" -> UiModeManager.MODE_NIGHT_AUTO
            else -> UiModeManager.MODE_NIGHT_NO // the app's default
        }
        if (mode == applied) return
        context.getSystemService(UiModeManager::class.java)?.setApplicationNightMode(mode)
        applied = mode
    }
}
