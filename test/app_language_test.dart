import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_app/features/settings/data/settings_repository_impl.dart';
import 'package:quran_app/features/settings/domain/app_language.dart';
import 'package:quran_app/features/settings/presentation/locale_provider.dart';
import 'package:quran_app/l10n/l10n.dart';
import 'package:quran_app/l10n/somali_fallback_localizations.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('SettingsRepositoryImpl language', () {
    test('is null until one is chosen, then round-trips', () async {
      SharedPreferences.setMockInitialValues({});
      final repository = SettingsRepositoryImpl(
        await SharedPreferences.getInstance(),
      );

      expect(await repository.getAppLanguage(), isNull);
      await repository.saveAppLanguage(AppLanguage.arabic);
      expect(await repository.getAppLanguage(), AppLanguage.arabic);
    });

    test('an unknown stored code reads as no choice', () async {
      SharedPreferences.setMockInitialValues({
        SettingsRepositoryImpl.appLanguageKey: 'xx',
      });
      final repository = SettingsRepositoryImpl(
        await SharedPreferences.getInstance(),
      );

      expect(await repository.getAppLanguage(), isNull);
    });
  });

  group('LocaleProvider', () {
    test('follows the device (null locale) until a language is set', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final provider = LocaleProvider(
        SettingsRepositoryImpl(prefs),
        initialLanguage: null,
      );
      var notified = 0;
      provider.addListener(() => notified++);

      expect(provider.locale, isNull);
      await provider.setLanguage(AppLanguage.somali);

      expect(provider.locale, const Locale('so'));
      expect(notified, 1);
      expect(prefs.getString(SettingsRepositoryImpl.appLanguageKey), 'so');
    });

    test('setting the current language again is a no-op', () async {
      SharedPreferences.setMockInitialValues({});
      final provider = LocaleProvider(
        SettingsRepositoryImpl(await SharedPreferences.getInstance()),
        initialLanguage: AppLanguage.english,
      );
      var notified = 0;
      provider.addListener(() => notified++);

      await provider.setLanguage(AppLanguage.english);

      expect(notified, 0);
    });
  });

  group('resolveAppLocale', () {
    test('picks the first device language the app is translated into', () {
      expect(
        resolveAppLocale(const [Locale('fr'), Locale('ar', 'EG')]),
        const Locale('ar'),
      );
      expect(resolveAppLocale(const [Locale('so', 'SO')]), const Locale('so'));
    });

    test('falls back to English', () {
      expect(resolveAppLocale(const [Locale('fr')]), const Locale('en'));
      expect(resolveAppLocale(null), const Locale('en'));
    });
  });

  test('every language defines every string the English template does', () {
    Set<String> keysOf(String code) {
      final arb =
          jsonDecode(File('lib/l10n/app_$code.arb').readAsStringSync())
              as Map<String, dynamic>;
      return arb.keys.where((key) => !key.startsWith('@')).toSet();
    }

    final english = keysOf('en');
    expect(keysOf('ar'), english);
    expect(keysOf('so'), english);
  });

  test('the Khatma reminder text resolves without a BuildContext', () {
    for (final language in AppLanguage.values) {
      final l10n = lookupAppLocalizations(Locale(language.code));
      expect(l10n.khatmaReminderTitle, isNotEmpty);
      expect(l10n.khatmaReminderBody, isNotEmpty);
    }
  });

  group('interface direction', () {
    Future<TextDirection> directionFor(
      WidgetTester tester,
      Locale locale,
    ) async {
      late TextDirection direction;
      await tester.pumpWidget(
        MaterialApp(
          locale: locale,
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: const [
            ...AppLocalizations.localizationsDelegates,
            ...somaliFallbackDelegates,
          ],
          home: Builder(
            builder: (context) {
              direction = Directionality.of(context);
              // A Material widget that needs MaterialLocalizations, so a
              // locale Flutter has none for would fail here.
              return const Scaffold(body: BackButton());
            },
          ),
        ),
      );
      return direction;
    }

    testWidgets('Arabic is right-to-left', (tester) async {
      expect(await directionFor(tester, const Locale('ar')), TextDirection.rtl);
    });

    testWidgets('Somali and English are left-to-right', (tester) async {
      expect(await directionFor(tester, const Locale('so')), TextDirection.ltr);
      expect(tester.takeException(), isNull);
      expect(await directionFor(tester, const Locale('en')), TextDirection.ltr);
    });
  });
}
