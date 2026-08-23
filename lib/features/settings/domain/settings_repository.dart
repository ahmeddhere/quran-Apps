/// The theme options the user can choose between.
enum AppThemeMode { light, dark, system }

/// Persists user interface preferences.
abstract class SettingsRepository {
  Future<AppThemeMode> getThemeMode();

  Future<void> saveThemeMode(AppThemeMode mode);

  /// The EveryAyah reciter key (see `Reciter.key`) chosen for audio
  /// downloads, or null if none has been chosen yet.
  Future<String?> getSelectedReciter();

  Future<void> saveSelectedReciter(String reciterKey);

  /// The translation edition key (see `TranslationEdition.key`) chosen in
  /// translation settings, or null if none has been chosen yet.
  Future<String?> getSelectedTranslation();

  Future<void> saveSelectedTranslation(String translationKey);

  /// Where continuous playback last stopped — null if it has never played.
  Future<(int surahNumber, int ayahNumber)?> getPlaybackPosition();

  Future<void> savePlaybackPosition(int surahNumber, int ayahNumber);
}
