import 'dart:async';
import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

/// Where a tapped notification should take the reader.
enum NotificationTarget {
  /// Prayer Times (Awqaat Salaat).
  prayerTimes,

  /// The Quran reader itself — nothing pushed on top of it.
  quran,
}

/// Turns a notification tap into a [NotificationTarget], and holds it in
/// [pending] until the reader is on screen to act on it.
///
/// Every local notification goes through the one plugin instance, and the
/// plugin keeps only the tap callback of the latest `initialize` call — so
/// each service passes [onResponse] to its own `initialize`, and [start] does
/// the same once at launch, before any service has run. That launch call is
/// also what reads a cold-start tap (the app closed when it was tapped).
///
/// The reader (always the root route) listens to [pending], clears whatever
/// is on top of it and opens the target — so the screen that happened to be
/// open last never decides where a tap lands.
class NotificationRouter {
  NotificationRouter._();

  static final NotificationRouter instance = NotificationRouter._();

  /// Payloads written on each notification.
  static const String prayerTimesPayload = 'prayer_times';
  static const String quranPayload = 'quran';

  /// Ids the services use, for notifications scheduled before payloads
  /// existed (they stay pending across an app update with no payload).
  static const int _khatmaId = 6461;
  static const int _prayerBaseId = 7720;
  static const int _prayerCount = 15;

  /// The target of the latest tap not yet handled, or null.
  final ValueNotifier<NotificationTarget?> pending = ValueNotifier(null);

  bool _started = false;

  /// Registers the tap callback and picks up a tap that launched the app.
  /// Never throws, and never waits long: with no activity (a headless engine
  /// started by the audio service) the plugin may never answer.
  Future<void> start([FlutterLocalNotificationsPlugin? plugin]) async {
    if (_started) return;
    if (!(Platform.isAndroid || Platform.isIOS || Platform.isMacOS)) return;
    _started = true;
    final p = plugin ?? FlutterLocalNotificationsPlugin();
    try {
      // No Darwin permission prompts here: asking stays with the onboarding
      // step and the services, as before.
      await p
          .initialize(
            settings: const InitializationSettings(
              android: AndroidInitializationSettings('@mipmap/ic_launcher'),
              iOS: DarwinInitializationSettings(
                requestAlertPermission: false,
                requestBadgePermission: false,
                requestSoundPermission: false,
              ),
              macOS: DarwinInitializationSettings(
                requestAlertPermission: false,
                requestBadgePermission: false,
                requestSoundPermission: false,
              ),
            ),
            onDidReceiveNotificationResponse: onResponse,
          )
          .timeout(const Duration(seconds: 5));
      final launch = await p.getNotificationAppLaunchDetails().timeout(
        const Duration(seconds: 5),
      );
      final response = launch?.notificationResponse;
      if (launch?.didNotificationLaunchApp == true && response != null) {
        onResponse(response);
      }
    } catch (error) {
      debugPrint('NotificationRouter: start failed ($error)');
    }
  }

  /// The plugin's tap callback (app in front, in the background or minimised).
  void onResponse(NotificationResponse response) {
    // A button that only acts in place (the Aadhan's "Stop") opens nothing.
    if (response.notificationResponseType ==
        NotificationResponseType.selectedNotificationAction) {
      return;
    }
    final target = targetFor(response.payload, response.id);
    if (target == null) return;
    // Re-set even when equal, so a second tap on the same kind still routes.
    pending.value = null;
    pending.value = target;
  }

  /// Hands the pending target to the caller once, and clears it.
  NotificationTarget? take() {
    final target = pending.value;
    pending.value = null;
    return target;
  }

  @visibleForTesting
  static NotificationTarget? targetFor(String? payload, int? id) {
    switch (payload) {
      case prayerTimesPayload:
        return NotificationTarget.prayerTimes;
      case quranPayload:
        return NotificationTarget.quran;
    }
    if (id == null) return null;
    if (id == _khatmaId) return NotificationTarget.quran;
    if (id >= _prayerBaseId && id < _prayerBaseId + _prayerCount) {
      return NotificationTarget.prayerTimes;
    }
    return null;
  }
}
