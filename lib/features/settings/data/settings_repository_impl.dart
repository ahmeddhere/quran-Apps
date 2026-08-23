import 'package:shared_preferences/shared_preferences.dart';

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
  static const String selectedReciterKey = 'selected_reciter';

  @override
  Future<String?> getSelectedReciter() async =>
      _prefs.getString(selectedReciterKey);

  @override
  Future<void> saveSelectedReciter(String reciterKey) =>
      _prefs.setString(selectedReciterKey, reciterKey);

  /// Storage key. Public so tests can assert on what was persisted.
  static const String selectedTranslationKey = 'selected_translation';

  @override
  Future<String?> getSelectedTranslation() async =>
      _prefs.getString(selectedTranslationKey);

  @override
  Future<void> saveSelectedTranslation(String translationKey) =>
      _prefs.setString(selectedTranslationKey, translationKey);

  /// Storage keys. Public so tests can assert on what was persisted.
  static const String playbackSurahKey = 'playback_surah';
  static const String playbackAyahKey = 'playback_ayah';

  @override
  Future<(int surahNumber, int ayahNumber)?> getPlaybackPosition() async {
    final surah = _prefs.getInt(playbackSurahKey);
    final ayah = _prefs.getInt(playbackAyahKey);
    if (surah == null || ayah == null) return null;
    return (surah, ayah);
  }

  @override
  Future<void> savePlaybackPosition(int surahNumber, int ayahNumber) async {
    await _prefs.setInt(playbackSurahKey, surahNumber);
    await _prefs.setInt(playbackAyahKey, ayahNumber);
  }
}
