import 'package:flutter/material.dart';

import '../domain/app_language.dart';
import '../domain/settings_repository.dart';

/// Holds the interface language and persists changes.
///
/// Seeded with [initialLanguage] read during startup, so the app never paints
/// one frame in the wrong language. Null until the reader picks one: the app
/// then follows the device's language if it is one of [AppLanguage], and
/// English otherwise (see `QuranApp`).
class LocaleProvider extends ChangeNotifier {
  final SettingsRepository _repository;

  LocaleProvider(this._repository, {required AppLanguage? initialLanguage})
    : _language = initialLanguage;

  AppLanguage? _language;

  /// The reader's explicit choice, or null to follow the device.
  AppLanguage? get language => _language;

  /// What `MaterialApp.locale` is given — null lets it resolve the device's.
  Locale? get locale => switch (_language) {
    null => null,
    final language => Locale(language.code),
  };

  Future<void> setLanguage(AppLanguage language) async {
    if (language == _language) return;
    _language = language;
    notifyListeners();
    await _repository.saveAppLanguage(language);
  }
}
