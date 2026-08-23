import 'package:flutter/foundation.dart';

import '../../settings/domain/settings_repository.dart';

/// Tracks which reciter is currently selected and persists the choice.
///
/// Seeded with [initialReciterKey] read during startup, so the reader menu's
/// "Reciter" row shows the right name on the first frame.
class ReciterProvider extends ChangeNotifier {
  final SettingsRepository _settings;

  ReciterProvider(this._settings, {String? initialReciterKey})
    : _selectedReciterKey = initialReciterKey;

  String? _selectedReciterKey;

  String? get selectedReciterKey => _selectedReciterKey;

  Future<void> select(String reciterKey) async {
    if (reciterKey == _selectedReciterKey) return;
    _selectedReciterKey = reciterKey;
    notifyListeners();
    await _settings.saveSelectedReciter(reciterKey);
  }
}
