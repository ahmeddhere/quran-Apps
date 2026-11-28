import 'dart:io';

import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest.dart' as tz;
import 'package:timezone/timezone.dart' as tz;

import '../../../core/notifications/notification_router.dart';

/// Schedules (or cancels) the one local notification behind Settings' Notify
/// switch: a reminder that fires once the reader's chosen time has passed on
/// a day they haven't touched their active `ReadingSession`.
///
/// Deliberately not a recurring/repeating notification. [sync] is called
/// every time something that could change whether today's reminder is still
/// warranted happens — the app starting, the active session's position
/// moving, or the Notify switch/time itself changing — and re-decides from
/// scratch which single occurrence (today's time, if still ahead and unread;
/// tomorrow's otherwise) should be the one pending. That sidesteps needing a
/// background callback to inspect "have they read today" at fire time, which
/// this plugin cannot do without a second, isolate-safe database connection.
class KhatmaReminderService {
  static const int _notificationId = 6461; // 'khat' on a phone keypad.
  static const String _channelId = 'khatma_reminder';

  final FlutterLocalNotificationsPlugin _plugin;

  KhatmaReminderService([FlutterLocalNotificationsPlugin? plugin])
    : _plugin = plugin ?? FlutterLocalNotificationsPlugin();

  bool _initialized = false;

  /// Local notifications are only wired up for the platforms this app
  /// actually ships on — [sync] no-ops everywhere else (Windows, in
  /// particular, is only ever used here for development).
  bool get _supported =>
      Platform.isAndroid || Platform.isIOS || Platform.isMacOS;

  Future<void> _ensureInitialized() async {
    if (_initialized) return;
    tz.initializeTimeZones();
    await _plugin.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
        iOS: DarwinInitializationSettings(),
        macOS: DarwinInitializationSettings(),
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

  /// Re-decides today's reminder from scratch.
  ///
  /// [enabled] is Settings' Notify switch. [hour]/[minute] (24-hour) is the
  /// reader-chosen reminder time. [lastReadAt] is the active reading
  /// session's own timestamp, or null for a device with no session yet.
  /// [text] is the notification's wording, in the interface language.
  Future<void> sync({
    required bool enabled,
    required int hour,
    required int minute,
    required DateTime? lastReadAt,
    required KhatmaReminderText text,
  }) async {
    if (!_supported) return;
    // Never worth taking the reader down over: a widget test's host platform
    // reporting as Android/iOS/macOS with no real plugin behind the channel,
    // a denied permission, a device with no exact-alarm support — every
    // failure here just means the reminder doesn't fire, not that reading
    // should stop working.
    try {
      if (!enabled) {
        await _plugin.cancel(id: _notificationId);
        return;
      }
      await _ensureInitialized();

      final now = DateTime.now();
      final readToday =
          lastReadAt != null &&
          lastReadAt.year == now.year &&
          lastReadAt.month == now.month &&
          lastReadAt.day == now.day;

      var fireAt = DateTime(now.year, now.month, now.day, hour, minute);
      // Already read today, or today's time has already passed: there is
      // nothing left to remind about before tomorrow's.
      if (readToday || !fireAt.isAfter(now)) {
        fireAt = fireAt.add(const Duration(days: 1));
      }

      await _plugin.zonedSchedule(
        id: _notificationId,
        title: text.title,
        body: text.body,
        scheduledDate: tz.TZDateTime.from(fireAt, tz.local),
        notificationDetails: NotificationDetails(
          android: AndroidNotificationDetails(
            _channelId,
            text.channelName,
            channelDescription: text.channelDescription,
          ),
          iOS: const DarwinNotificationDetails(),
          macOS: const DarwinNotificationDetails(),
        ),
        // Not `alarmClock`/`exact*`: a reminder is not time-critical enough
        // to ask for the exact-alarm permission Android 12+ gates behind an
        // extra user prompt, and "roughly on time" is fine for this.
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        payload: NotificationRouter.quranPayload,
      );
    } catch (_) {
      // Swallowed — see the note above.
    }
  }
}

/// The reminder's user-facing wording, already in the interface language —
/// this service has no `BuildContext` to look it up from itself.
class KhatmaReminderText {
  final String title;
  final String body;

  /// The Android notification channel's name and description, as shown in
  /// the system's notification settings for this app.
  final String channelName;
  final String channelDescription;

  const KhatmaReminderText({
    required this.title,
    required this.body,
    required this.channelName,
    required this.channelDescription,
  });
}
