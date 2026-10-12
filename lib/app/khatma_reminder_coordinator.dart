import 'dart:async';
import 'dart:ui';

import '../features/sessions/presentation/reading_session_provider.dart';
import '../features/settings/data/khatma_reminder_service.dart';
import '../features/settings/presentation/locale_provider.dart';
import '../features/settings/presentation/reading_preferences_provider.dart';
import '../l10n/l10n.dart';

/// Keeps [KhatmaReminderService]'s one scheduled notification in step with
/// the two things that decide it: Settings' Notify switch/time
/// ([ReadingPreferencesProvider]) and whether the active session has been
/// read today ([ReadingSessionProvider]) — and with the interface language
/// ([LocaleProvider]) its text is written in.
///
/// A plain listener pair rather than a [ChangeNotifier] itself — nothing
/// reads this object's own state, it only reacts to the two providers it
/// watches. Lives for the app's whole life, the same as the providers it
/// listens to, so there is no [dispose] call outside of tests.
class KhatmaReminderCoordinator {
  final KhatmaReminderService _service;
  final ReadingPreferencesProvider _preferences;
  final ReadingSessionProvider _sessions;
  final LocaleProvider _locale;

  /// The last state actually sent to [_service], so a page turn that leaves
  /// "read today" true doesn't re-issue a platform-channel call on every
  /// single one of them.
  (bool, int, bool, String)? _lastSynced;

  KhatmaReminderCoordinator(
    this._service,
    this._preferences,
    this._sessions,
    this._locale,
  ) {
    _preferences.addListener(_sync);
    _sessions.addListener(_sync);
    _locale.addListener(_sync);
    _sync();
  }

  void _sync() {
    final enabled = _preferences.khatmaNotify;
    final minutes = _preferences.khatmaNotifyMinutes;
    final lastReadAt = _sessions.activeSession?.lastReadAt;
    final now = DateTime.now();
    final readToday =
        lastReadAt != null &&
        lastReadAt.year == now.year &&
        lastReadAt.month == now.month &&
        lastReadAt.day == now.day;

    // Resolved the same way `MaterialApp` resolves it, since this runs
    // outside any widget's Localizations: the reader's choice, or the device's.
    final locale =
        _locale.locale ?? resolveAppLocale(PlatformDispatcher.instance.locales);

    final state = (enabled, minutes, readToday, locale.languageCode);
    if (state == _lastSynced) return;
    _lastSynced = state;

    final l10n = lookupAppLocalizations(locale);
    unawaited(
      _service.sync(
        enabled: enabled,
        hour: minutes ~/ 60,
        minute: minutes % 60,
        lastReadAt: lastReadAt,
        text: KhatmaReminderText(
          title: l10n.khatmaReminderTitle,
          body: l10n.khatmaReminderBody,
          channelName: l10n.khatmaReminderChannelName,
          channelDescription: l10n.khatmaReminderChannelDescription,
        ),
      ),
    );
  }

  void dispose() {
    _preferences.removeListener(_sync);
    _sessions.removeListener(_sync);
    _locale.removeListener(_sync);
  }
}
