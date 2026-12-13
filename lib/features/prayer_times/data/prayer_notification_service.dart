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

  /// Whether the phone lets this app notify at all. Blocked, nothing shows
  /// and no Aadhan plays, whatever the settings here say.
  Future<bool> canNotify();

  /// Asks for that permission; where Android no longer shows its prompt
  /// (refused before), opens the app's notification page instead.
  Future<void> allowNotify();

  /// Whether the Aadhan can go off at the exact minute. Without Android's
  /// "Alarms & reminders" permission it may come up to an hour late.
  Future<bool> canBeExact();

  /// Opens the system page for that permission; completes on return.
  Future<void> requestExact();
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
///
/// It plays as an alarm, at the phone's alarm volume: as a notification
/// sound it was mute on every phone left on vibrate or silent.
class LocalPrayerNotifier implements PrayerNotifier {
  /// Ids [_baseId] .. [_baseId] + [maxScheduled] - 1 belong to this service.
  static const int _baseId = 7720;
  static const int maxScheduled = 15;

  /// The "Stop Aadhan" action. The plugin cancels the notification itself
  /// — which stops its sound — before any Dart runs.
  static const String stopAdhanActionId = 'stop_adhan';

  /// One channel per sound/vibration combination; Aadhan channels also
  /// carry the voice, so picking another voice makes a new channel rather
  /// than being ignored by an existing one. `prayer_adhan_alarm_`, since the
  /// older `prayer_adhan_<voice>` channels are stuck with the notification
  /// volume (see [_oldAdhanChannelIds]).
  static String channelId(PrayerAlertMode mode, AdhanVoice? voice) =>
      switch (mode) {
        PrayerAlertMode.silent => 'prayer_silent',
        PrayerAlertMode.vibrate => 'prayer_vibrate',
        PrayerAlertMode.sound =>
          voice == null
              ? 'prayer_sound_novib'
              : 'prayer_adhan_alarm_${voice.name}_novib',
        PrayerAlertMode.soundVibrate =>
          voice == null ? 'prayer_sound' : 'prayer_adhan_alarm_${voice.name}',
      };

  /// Aadhan channels from before it played as an alarm; removed so the
  /// phone's settings don't list each voice twice.
  static Iterable<String> get _oldAdhanChannelIds => [
    for (final v in AdhanVoice.values) ...[
      'prayer_adhan_${v.name}',
      'prayer_adhan_${v.name}_novib',
    ],
  ];

  final FlutterLocalNotificationsPlugin _plugin;
  bool _initialized = false;

  /// Whether a sync may put up the system's notification prompt. Off for
  /// the refresh at app start, which the reader did not ask for.
  final bool askPermission;

  LocalPrayerNotifier({
    FlutterLocalNotificationsPlugin? plugin,
    this.askPermission = true,
  }) : _plugin = plugin ?? FlutterLocalNotificationsPlugin();

  bool get _supported => Platform.isAndroid || Platform.isIOS;

  Future<void> _ensureInitialized() async {
    if (_initialized) return;
    tz.initializeTimeZones();
    await _plugin.initialize(
      settings: InitializationSettings(
        android: const AndroidInitializationSettings('@mipmap/ic_launcher'),
        iOS: DarwinInitializationSettings(
          requestAlertPermission: askPermission,
          requestBadgePermission: askPermission,
          requestSoundPermission: askPermission,
        ),
      ),
      // The plugin keeps only the latest callback: pass the router's on.
      onDidReceiveNotificationResponse: NotificationRouter.instance.onResponse,
    );
    if (Platform.isAndroid && askPermission) {
      await _android?.requestNotificationsPermission();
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
        // Heard with the phone on vibrate or silent too. The short sound
        // stays an ordinary notification.
        audioAttributesUsage: adhan == null
            ? AudioAttributesUsage.notification
            : AudioAttributesUsage.alarm,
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

  AndroidFlutterLocalNotificationsPlugin? get _android => _plugin
      .resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin
      >();

  @override
  Future<bool> canNotify() async {
    if (!Platform.isAndroid) return true;
    try {
      return await _android?.areNotificationsEnabled() ?? true;
    } catch (_) {
      // Unknown: no false alarm.
      return true;
    }
  }

  @override
  Future<void> allowNotify() async {
    if (!Platform.isAndroid) return;
    try {
      await _android?.requestNotificationsPermission();
    } catch (_) {
      // Another prompt is up; the settings page below still works.
    }
    if (await canNotify()) return;
    try {
      await _plugin.openAppNotificationSettings();
    } catch (_) {
      // No such page on this phone.
    }
  }

  @override
  Future<bool> canBeExact() async {
    if (!Platform.isAndroid) return true;
    try {
      return await _android?.canScheduleExactNotifications() ?? false;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<void> requestExact() async {
    if (!Platform.isAndroid) return;
    try {
      await _android?.requestExactAlarmsPermission();
    } catch (_) {
      // No such page on this phone: prayers stay on inexact alarms.
    }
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
      // Before the cancels, so a failure here leaves the old schedule alone.
      if (enabled) await _ensureInitialized();
      for (var i = 0; i < maxScheduled; i++) {
        await _plugin.cancel(id: _baseId + i);
      }
      if (!enabled) return;

      final scheduleMode = await canBeExact()
          ? AndroidScheduleMode.exactAllowWhileIdle
          : AndroidScheduleMode.inexactAllowWhileIdle;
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
          androidScheduleMode: scheduleMode,
        );
      }
      // Last: nothing scheduled uses them any more.
      for (final old in _oldAdhanChannelIds) {
        await _android?.deleteNotificationChannel(channelId: old);
      }
    } catch (_) {
      // Swallowed — see the note above.
    }
  }
}
