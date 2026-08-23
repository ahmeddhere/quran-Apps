import 'package:flutter/foundation.dart';

import '../../settings/domain/settings_repository.dart';

/// Tracks which translation edition is currently selected and persists the
/// choice.
///
/// Seeded with [initialTranslationKey] read during startup, so translation
/// settings shows the right edition on the first frame.
class TranslationProvider extends ChangeNotifier {
  final SettingsRepository _settings;

  TranslationProvider(this._settings, {String? initialTranslationKey})
    : _selectedTranslationKey = initialTranslationKey;

  String? _selectedTranslationKey;

  String? get selectedTranslationKey => _selectedTranslationKey;

  Future<void> select(String translationKey) async {
    if (translationKey == _selectedTranslationKey) return;
    _selectedTranslationKey = translationKey;
    notifyListeners();
    await _settings.saveSelectedTranslation(translationKey);
  }
}
