import 'dart:io';

import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest.dart' as tz;
import 'package:timezone/timezone.dart' as tz;

import '../../../core/notifications/notification_router.dart';
import '../domain/prayer_alerts.dart';
import '../domain/prayer_times_calculator.dart';

/// The wording of a prayer notification, already in the interface language —
/// the service has no `BuildContext` to look it up itself.
class PrayerNotificationText {
  final String Function(Prayer prayer) title;
  final String Function(Prayer prayer) body;
  final String channelName;
  final String channelDescription;

  /// The Android channel name for one alert mode (and voice, when the
  /// Aadhan plays — null otherwise). Each combination is its own channel,
  /// since a channel's sound and vibration are fixed once created. Null
  /// falls back to [channelName].
  final String Function(PrayerAlertMode mode, AdhanVoice? voice)?
  channelNameFor;

  /// The "Stop Aadhan" button on a notification that plays the Aadhan.
  final String stopAdhanLabel;

  const PrayerNotificationText({
    required this.title,
    required this.body,
    required this.channelName,
    required this.channelDescription,
    this.channelNameFor,
    this.stopAdhanLabel = 'Stop',
  });
}

/// Keeps prayer-time notifications scheduled, or cancels them.
abstract class PrayerNotifier {
  Future<void> sync({
    required bool enabled,
    required List<(Prayer, DateTime)> upcoming,
    required PrayerNotificationText text,

    /// Each prayer's own settings; a prayer missing here uses the default.
    required Map<Prayer, PrayerAlertSetting> alerts,
    required AdhanVoice voice,

    /// What Fajr plays instead of [voice] — its Aadhan has an extra line.
    required AdhanVoice fajrVoice,
  });
}

/// Schedules one notification per upcoming prayer (sunrise skipped), the
/// same way the Khatma reminder schedules its own: plain one-off local
/// notifications, re-decided from scratch on every [sync].
///
/// Times shift a little every day and with the reader's location, so
/// nothing repeats on its own; a rolling window of the next few days is
/// written each time Prayer Times opens or its settings are saved.
///
/// The Aadhan is the notification's own channel sound, so it plays with the
/// app closed — and stops the moment the notification goes: a tap on it
/// (auto-cancel), a swipe, or its "Stop Aadhan" button. Android 12+ also
/// silences it on either volume key; the app does the same on older phones
/// while it is on screen (see MainActivity).
class LocalPrayerNotifier implements PrayerNotifier {
  /// Ids [_baseId] .. [_baseId] + [maxScheduled] - 1 belong to this service.
  static const int _baseId = 7720;
  static const int maxScheduled = 15;

  /// The "Stop Aadhan" action. The plugin cancels the notification itself
  /// — which stops its sound — before any Dart runs.
  static const String stopAdhanActionId = 'stop_adhan';

  /// One channel per sound/vibration combination; Aadhan channels also
  /// carry the voice, so picking another voice makes a new channel rather
  /// than being ignored by an existing one. The ids used before per-prayer
  /// settings (`prayer_adhan_<voice>`, `prayer_vibrate`) keep their meaning.
  static String channelId(PrayerAlertMode mode, AdhanVoice? voice) =>
      switch (mode) {
        PrayerAlertMode.silent => 'prayer_silent',
        PrayerAlertMode.vibrate => 'prayer_vibrate',
        PrayerAlertMode.sound =>
          voice == null
              ? 'prayer_sound_novib'
              : 'prayer_adhan_${voice.name}_novib',
        PrayerAlertMode.soundVibrate =>
          voice == null ? 'prayer_sound' : 'prayer_adhan_${voice.name}',
      };

  final FlutterLocalNotificationsPlugin _plugin;
  bool _initialized = false;

  LocalPrayerNotifier([FlutterLocalNotificationsPlugin? plugin])
    : _plugin = plugin ?? FlutterLocalNotificationsPlugin();

  bool get _supported => Platform.isAndroid || Platform.isIOS;

  Future<void> _ensureInitialized() async {
    if (_initialized) return;
    tz.initializeTimeZones();
    await _plugin.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
        iOS: DarwinInitializationSettings(),
      ),
      // The plugin keeps only the latest callback: pass the router's on.
      onDidReceiveNotificationResponse: NotificationRouter.instance.onResponse,
    );
    if (Platform.isAndroid) {
      await _plugin
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >()
          ?.requestNotificationsPermission();
    }
    _initialized = true;
  }

  /// What one prayer's notification looks and sounds like.
  static NotificationDetails detailsFor(
    PrayerAlertSetting setting,
    AdhanVoice voice,
    PrayerNotificationText text,
  ) {
    final mode = setting.mode;
    final adhan = setting.playsAdhan ? voice : null;
    return NotificationDetails(
      android: AndroidNotificationDetails(
        channelId(mode, adhan),
        text.channelNameFor?.call(mode, adhan) ?? text.channelName,
        channelDescription: text.channelDescription,
        // High: shown as a pop-up (heads-up) over whatever is on screen,
        // like the app's other notifications.
        importance: Importance.high,
        priority: Priority.high,
        visibility: NotificationVisibility.public,
        playSound: mode.hasSound,
        // No sound named: the phone's own notification sound.
        sound: adhan == null
            ? null
            : RawResourceAndroidNotificationSound(adhan.rawName),
        enableVibration: mode.hasVibration,
        actions: adhan == null
            ? null
            : [
                AndroidNotificationAction(
                  stopAdhanActionId,
                  text.stopAdhanLabel,
                  // Cancels by default — which is what stops the sound.
                ),
              ],
      ),
      iOS: DarwinNotificationDetails(presentSound: mode.hasSound),
    );
  }

  @override
  Future<void> sync({
    required bool enabled,
    required List<(Prayer, DateTime)> upcoming,
    required PrayerNotificationText text,
    required Map<Prayer, PrayerAlertSetting> alerts,
    required AdhanVoice voice,
    required AdhanVoice fajrVoice,
  }) async {
    if (!_supported) return;
    // A denied permission or a missing plugin only means no notification —
    // never a reason for the prayer table itself to fail.
    try {
      for (var i = 0; i < maxScheduled; i++) {
        await _plugin.cancel(id: _baseId + i);
      }
      if (!enabled) return;
      await _ensureInitialized();

      final details = <Prayer, NotificationDetails>{};
      final now = DateTime.now();
      var id = _baseId;
      for (final (prayer, time) in upcoming) {
        if (!prayer.isPrayer || !time.isAfter(now)) continue;
        final setting = alerts[prayer] ?? const PrayerAlertSetting();
        if (!setting.enabled) continue;
        if (id >= _baseId + maxScheduled) break;
        await _plugin.zonedSchedule(
          id: id++,
          title: text.title(prayer),
          body: text.body(prayer),
          scheduledDate: tz.TZDateTime.from(time, tz.local),
          notificationDetails: details[prayer] ??= detailsFor(
            setting,
            prayer == Prayer.fajr ? fajrVoice : voice,
            text,
          ),
          payload: NotificationRouter.prayerTimesPayload,
          // Inexact, like the Khatma reminder: exact alarms need an extra
          // Android 12+ permission prompt. Android may deliver a few minutes
          // late while the phone sleeps.
          androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        );
      }
    } catch (_) {
      // Swallowed — see the note above.
    }
  }
}
