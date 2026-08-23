import 'package:flutter/material.dart';

import '../domain/settings_repository.dart';

/// Holds the active theme and persists changes.
///
/// Seeded with [initialMode] read during startup, so the app never paints one
/// frame in the wrong theme.
class ThemeProvider extends ChangeNotifier {
  final SettingsRepository _repository;

  ThemeProvider(this._repository, {required AppThemeMode initialMode})
    : _mode = initialMode;

  AppThemeMode _mode;

  ThemeMode get themeMode => switch (_mode) {
    AppThemeMode.light => ThemeMode.light,
    AppThemeMode.dark => ThemeMode.dark,
    AppThemeMode.system => ThemeMode.system,
  };

  /// Whether the app is currently rendering dark, resolving
  /// [AppThemeMode.system] against the brightness on screen.
  bool isDark(BuildContext context) => switch (_mode) {
    AppThemeMode.dark => true,
    AppThemeMode.light => false,
    AppThemeMode.system =>
      MediaQuery.platformBrightnessOf(context) == Brightness.dark,
  };

  /// Flips between explicit light and dark. Resolving `system` first means the
  /// very first tap always visibly changes something.
  Future<void> toggleDarkMode(BuildContext context) =>
      setThemeMode(isDark(context) ? AppThemeMode.light : AppThemeMode.dark);

  Future<void> setThemeMode(AppThemeMode mode) async {
    if (mode == _mode) return;
    _mode = mode;
    notifyListeners();
    await _repository.saveThemeMode(mode);
  }
}
