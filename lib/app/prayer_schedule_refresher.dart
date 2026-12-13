import 'dart:async';

import 'package:flutter/widgets.dart';

import '../features/prayer_times/presentation/prayer_times_labels.dart';
import '../features/prayer_times/presentation/prayer_times_provider.dart';
import '../features/settings/presentation/locale_provider.dart';
import '../l10n/l10n.dart';

/// Keeps the Aadhan going for a reader who never opens Prayer Times.
///
/// Prayer notifications are written only a few days ahead; this writes them
/// again when the app starts and when it comes back to the front, at most
/// once every [interval]. Only with the app in front: an engine the audio
/// service started headless has no activity for the plugin to work with.
class PrayerScheduleRefresher {
  static const Duration interval = Duration(hours: 6);

  final Future<bool> Function() _refresh;
  final DateTime Function() _clock;
  late final AppLifecycleListener _lifecycle;
  DateTime? _refreshedAt;
  bool _busy = false;

  PrayerScheduleRefresher(
    LocaleProvider locale, {
    Future<bool> Function()? refresh,
    DateTime Function()? clock,
  }) : _refresh = refresh ?? (() => _refreshSaved(locale)),
       _clock = clock ?? DateTime.now {
    _lifecycle = AppLifecycleListener(onResume: () => unawaited(_run()));
    if (WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed) {
      unawaited(_run());
    }
  }

  static Future<bool> _refreshSaved(LocaleProvider locale) =>
      PrayerTimesProvider.refreshSchedule(
        notificationText: () => prayerNotificationText(
          lookupAppLocalizations(
            locale.locale ??
                resolveAppLocale(
                  WidgetsBinding.instance.platformDispatcher.locales,
                ),
          ),
        ),
      );

  Future<void> _run() async {
    final now = _clock();
    final last = _refreshedAt;
    if (_busy || (last != null && now.difference(last).abs() < interval)) {
      return;
    }
    _busy = true;
    try {
      if (await _refresh()) _refreshedAt = now;
    } on Object catch (error) {
      // Tried again the next time the app comes to the front.
      debugPrint('PrayerScheduleRefresher: $error');
    } finally {
      _busy = false;
    }
  }

  void dispose() => _lifecycle.dispose();
}
