import 'package:shared_preferences/shared_preferences.dart';

import '../../translation/domain/reader_content_mode.dart';
import '../domain/app_language.dart';
import '../domain/settings_repository.dart';

/// Stores preferences in [SharedPreferences].
///
/// The stored strings are the wire format for [AppThemeMode] and must stay
/// stable, or existing installs lose their theme choice on upgrade.
class SettingsRepositoryImpl implements SettingsRepository {
  /// Storage key. Public so tests can assert on what was persisted.
  static const String themeModeKey = 'theme_mode';

  /// What a device with nothing stored gets.
  ///
  /// Light rather than [AppThemeMode.system]: a Mushaf is paper, and the
  /// reader's dark mode is a deliberate choice to read against a dark ground
  /// rather than a preference inherited from the phone's chrome. Following the
  /// system would open the app on a dark page for anyone whose phone happens
  /// to be dark, which is not what a first launch should look like. Dark mode
  /// is one tap away in either menu, and once chosen it is remembered.
  static const AppThemeMode _fallback = AppThemeMode.light;

  final SharedPreferences _prefs;

  const SettingsRepositoryImpl(this._prefs);

  @override
  Future<AppThemeMode> getThemeMode() async {
    final stored = _prefs.getString(themeModeKey);
    return AppThemeMode.values.firstWhere(
      (mode) => mode.name == stored,
      orElse: () => _fallback,
    );
  }

  @override
  Future<void> saveThemeMode(AppThemeMode mode) =>
      _prefs.setString(themeModeKey, mode.name);

  /// Storage key. Public so tests can assert on what was persisted.
  static const String selectedTranslationKey = 'selected_translation';

  @override
  Future<String?> getSelectedTranslation() async {
    final stored = _prefs.getString(selectedTranslationKey);
    // The old QuranEnc Somali edition was replaced by the bundled Abduh
    // translation; carry an existing choice over to the new key.
    return stored == 'somali_yacob' ? 'somali_abduh' : stored;
  }

  @override
  Future<void> saveSelectedTranslation(String translationKey) =>
      _prefs.setString(selectedTranslationKey, translationKey);

  /// Storage key. Public so tests can assert on what was persisted.
  static const String readerModeKey = 'reader_content_mode';

  @override
  Future<ReaderContentMode> getReaderMode() async {
    final stored = _prefs.getString(readerModeKey);
    return ReaderContentMode.values.firstWhere(
      (mode) => mode.name == stored,
      orElse: () => ReaderContentMode.mushaf,
    );
  }

  @override
  Future<void> saveReaderMode(ReaderContentMode mode) =>
      _prefs.setString(readerModeKey, mode.name);

  /// Storage key. Public so tests can assert on what was persisted. Holds
  /// [AppLanguage.code].
  static const String appLanguageKey = 'app_language';

  @override
  Future<AppLanguage?> getAppLanguage() async =>
      AppLanguage.fromCode(_prefs.getString(appLanguageKey));

  @override
  Future<void> saveAppLanguage(AppLanguage language) =>
      _prefs.setString(appLanguageKey, language.code);
}
