import 'dart:io';

import 'package:flutter_local_notifications/flutter_local_notifications.dart';

/// The one runtime permission asked for up front: notifications — the
/// recitation player, background downloads and the Khatma reminder all show
/// one. Location is deliberately not here: Qibla asks for it the moment it is
/// opened, where the reason is obvious.
abstract class NotificationPermission {
  /// Whether this platform has a runtime notification prompt to show at all.
  bool get isRelevant;

  /// Whether notifications can already be posted (granted, or not gated by the
  /// OS version).
  Future<bool> isGranted();

  /// Shows the system prompt; returns whether it ended up granted.
  Future<bool> request();
}

class PluginNotificationPermission implements NotificationPermission {
  final FlutterLocalNotificationsPlugin _plugin;

  PluginNotificationPermission([FlutterLocalNotificationsPlugin? plugin])
    : _plugin = plugin ?? FlutterLocalNotificationsPlugin();

  @override
  bool get isRelevant => Platform.isAndroid || Platform.isIOS;

  @override
  Future<bool> isGranted() async {
    try {
      if (Platform.isAndroid) {
        return await _plugin
                .resolvePlatformSpecificImplementation<
                  AndroidFlutterLocalNotificationsPlugin
                >()
                ?.areNotificationsEnabled() ??
            true;
      }
      if (Platform.isIOS) {
        final options = await _plugin
            .resolvePlatformSpecificImplementation<
              IOSFlutterLocalNotificationsPlugin
            >()
            ?.checkPermissions();
        return options?.isEnabled ?? false;
      }
    } catch (_) {}
    return false;
  }

  @override
  Future<bool> request() async {
    try {
      if (Platform.isAndroid) {
        final granted = await _plugin
            .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin
            >()
            ?.requestNotificationsPermission();
        return granted ?? false;
      }
      if (Platform.isIOS) {
        final granted = await _plugin
            .resolvePlatformSpecificImplementation<
              IOSFlutterLocalNotificationsPlugin
            >()
            ?.requestPermissions(alert: true, badge: true, sound: true);
        return granted ?? false;
      }
    } catch (_) {
      // A failing prompt must never trap the reader on this screen.
    }
    return false;
  }
}
