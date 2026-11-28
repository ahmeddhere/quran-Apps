package com.example.quran_app

import android.app.NotificationManager
import android.content.Context
import android.media.AudioAttributes
import android.media.AudioManager
import android.os.Build

// Stops a prayer notification's Aadhan on a volume key press while the app
// is on screen — see MainActivity.dispatchKeyEvent.
//
// The Aadhan is the notification channel's own sound (see
// lib/features/prayer_times/data/prayer_notification_service.dart), so
// cancelling the notification stops it at once. Android 12+ already
// silences a playing notification sound on any volume key, system-wide;
// this covers older phones, and leaves the key alone when nothing plays.
object PrayerAdhanStopper {
    // Same ids as LocalPrayerNotifier in Dart.
    private const val BASE_ID = 7720
    private const val COUNT = 15

    // Longer than any bundled Aadhan: past this a notification still in the
    // shade has long gone quiet, and the volume key keeps its usual job.
    private const val PLAYING_WINDOW_MS = 6 * 60 * 1000L

    // True when an Aadhan was playing and has been stopped.
    fun stopIfPlaying(context: Context): Boolean {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.M) return false
        return try {
            val manager = context.getSystemService(NotificationManager::class.java) ?: return false
            val now = System.currentTimeMillis()
            val adhan = manager.activeNotifications.filter {
                it.id >= BASE_ID && it.id < BASE_ID + COUNT &&
                    now - it.postTime in 0 until PLAYING_WINDOW_MS &&
                    (Build.VERSION.SDK_INT < Build.VERSION_CODES.O ||
                        it.notification.channelId?.startsWith("prayer_adhan_") == true)
            }
            if (adhan.isEmpty() || !notificationSoundPlaying(context)) return false
            adhan.forEach { manager.cancel(it.tag, it.id) }
            true
        } catch (e: Exception) {
            false
        }
    }

    private fun notificationSoundPlaying(context: Context): Boolean {
        // Before Android 8 there is no way to ask; the time window decides.
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return true
        val audio = context.getSystemService(AudioManager::class.java) ?: return true
        return audio.activePlaybackConfigurations.any {
            when (it.audioAttributes.usage) {
                AudioAttributes.USAGE_NOTIFICATION,
                AudioAttributes.USAGE_NOTIFICATION_EVENT,
                AudioAttributes.USAGE_ALARM -> true
                else -> false
            }
        }
    }
}
