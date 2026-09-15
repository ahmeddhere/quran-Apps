import '../../translation/domain/reader_content_mode.dart';

/// The theme options the user can choose between.
enum AppThemeMode { light, dark, system }

/// Persists user interface preferences.
abstract class SettingsRepository {
  Future<AppThemeMode> getThemeMode();

  Future<void> saveThemeMode(AppThemeMode mode);

  /// The translation edition key (see `TranslationEdition.key`) chosen in
  /// translation settings, or null if none has been chosen yet.
  Future<String?> getSelectedTranslation();

  Future<void> saveSelectedTranslation(String translationKey);

  /// Whether the reader last showed the Mushaf or the translation view.
  /// Defaults to [ReaderContentMode.mushaf].
  Future<ReaderContentMode> getReaderMode();

  Future<void> saveReaderMode(ReaderContentMode mode);
}
