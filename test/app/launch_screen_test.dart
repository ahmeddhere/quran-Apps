// The Android launch screen is drawn from XML and Kotlin, which cannot import
// the app's palette or keys: this keeps the copies there equal to them.
import 'dart:io';

import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_app/core/theme/app_palette.dart';
import 'package:quran_app/features/settings/data/settings_repository_impl.dart';
import 'package:quran_app/features/settings/domain/settings_repository.dart';

const _main = 'android/app/src/main';

Color _launchPaper(String folder) {
  final xml = File('$_main/res/$folder/colors.xml').readAsStringSync();
  final hex = RegExp(
    '"launch_paper">#([0-9A-Fa-f]{6})<',
  ).firstMatch(xml)!.group(1)!;
  return Color(0xFF000000 | int.parse(hex, radix: 16));
}

void main() {
  test('the launch screen is the paper of the theme chosen in the app', () {
    expect(_launchPaper('values'), AppPalette.mushafPage);
    expect(_launchPaper('values-night-v31'), AppPalette.mushafPageNight);
  });

  test('Kotlin reads the theme under the key and names Dart saves', () {
    final kotlin = File(
      '$_main/kotlin/com/example/quran_app/LaunchNightMode.kt',
    ).readAsStringSync();
    expect(
      kotlin,
      contains('"flutter.${SettingsRepositoryImpl.themeModeKey}"'),
    );
    for (final mode in [AppThemeMode.dark, AppThemeMode.system]) {
      expect(kotlin, contains('"${mode.name}" ->'));
    }
  });
}
