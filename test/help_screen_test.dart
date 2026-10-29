// The Help guide: topics grouped in four sections, each row opening in place
// onto what the feature is and its numbered steps, one topic at a time; a
// search narrows the list by any word in a topic. In every interface
// language — and Arabic laid out right-to-left like the rest of the app.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_app/core/theme/app_theme.dart';
import 'package:quran_app/core/utils/arabic_text.dart';
import 'package:quran_app/features/help/presentation/help_screen.dart';
import 'package:quran_app/l10n/l10n.dart';
import 'package:quran_app/l10n/somali_fallback_localizations.dart';

void main() {
  Future<AppLocalizations> pumpHelp(WidgetTester tester, Locale locale) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(600, 1000);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        locale: locale,
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: const [
          ...AppLocalizations.localizationsDelegates,
          ...somaliFallbackDelegates,
        ],
        home: const HelpScreen(),
      ),
    );
    await tester.pumpAndSettle();
    return lookupAppLocalizations(locale);
  }

  for (final code in ['en', 'ar', 'so']) {
    testWidgets('$code: a topic explains the feature, then its steps', (
      tester,
    ) async {
      final l10n = await pumpHelp(tester, Locale(code));

      expect(find.text(l10n.commonHelp), findsOneWidget);
      expect(find.text(l10n.helpGroupReading), findsOneWidget);
      // Closed until tapped: each row shows only its one-line summary.
      expect(find.text(l10n.helpReadingStep1), findsNothing);
      expect(find.text(l10n.helpReadingAbout), findsOneWidget);

      await tester.tap(find.text(l10n.helpReadingTitle));
      await tester.pumpAndSettle();

      // What it is comes first, then how to use it, then the steps.
      // The full explanation leads the body (the row's faded summary line
      // above it is the same text).
      final about = tester
          .getTopLeft(find.text(l10n.helpReadingAbout).last)
          .dy;
      final howTo = tester.getTopLeft(find.text(l10n.helpHowToUse)).dy;
      final firstStep = tester.getTopLeft(find.text(l10n.helpReadingStep1)).dy;
      expect(about, lessThan(howTo));
      expect(howTo, lessThan(firstStep));

      for (final step in [
        l10n.helpReadingStep1,
        l10n.helpReadingStep2,
        l10n.helpReadingStep3,
        l10n.helpReadingStep4,
      ]) {
        expect(find.text(step), findsOneWidget);
      }

      expect(
        Directionality.of(tester.element(find.byType(ListView))),
        code == 'ar' ? TextDirection.rtl : TextDirection.ltr,
      );
    });
  }

  testWidgets('every feature has its own topic, down to Settings', (
    tester,
  ) async {
    final l10n = await pumpHelp(tester, const Locale('en'));

    for (final title in [
      l10n.helpReadingTitle,
      l10n.helpFindTitle,
      l10n.helpBookmarksTitle,
      l10n.helpAyahTitle,
      l10n.helpAudioTitle,
      l10n.helpAutoScrollTitle,
      l10n.helpWirdTitle,
      l10n.helpSubacTitle,
      l10n.helpMacalinTitle,
      l10n.helpTranslationTitle,
      l10n.helpSessionsTitle,
      l10n.helpHadithTitle,
      l10n.helpFiqhTitle,
      l10n.helpLibraryTitle,
      l10n.helpToolsTitle,
      l10n.helpSettingsTitle,
    ]) {
      await tester.scrollUntilVisible(
        find.text(title),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text(title), findsOneWidget, reason: title);
    }
  });

  testWidgets('opening one topic closes the one before', (tester) async {
    final l10n = await pumpHelp(tester, const Locale('en'));
    await tester.tap(find.text(l10n.helpReadingTitle));
    await tester.pumpAndSettle();
    expect(find.text(l10n.helpReadingStep1), findsOneWidget);

    await tester.tap(find.text(l10n.helpFindTitle));
    await tester.pumpAndSettle();
    expect(find.text(l10n.helpFindStep1), findsOneWidget);
    expect(find.text(l10n.helpReadingStep1), findsNothing);

    // ...and tapping the open one closes it.
    await tester.tap(find.text(l10n.helpFindTitle));
    await tester.pumpAndSettle();
    expect(find.text(l10n.helpFindStep1), findsNothing);
  });

  testWidgets('search narrows to matching topics, opening a lone match', (
    tester,
  ) async {
    final l10n = await pumpHelp(tester, const Locale('en'));
    await tester.enterText(find.byKey(const Key('help-search')), 'tarjuma translator');
    await tester.pumpAndSettle();

    expect(find.text(l10n.helpTranslationTitle), findsOneWidget);
    expect(find.text(l10n.helpReadingTitle), findsNothing);
    expect(find.text(l10n.helpGroupListening), findsNothing);
    // The only match is opened, steps and all — and can still be closed.
    expect(find.text(l10n.helpTranslationStep1), findsOneWidget);
    await tester.tap(find.text(l10n.helpTranslationTitle));
    await tester.pumpAndSettle();
    expect(find.text(l10n.helpTranslationStep1), findsNothing);
  });

  testWidgets('Arabic search matches without diacritics', (tester) async {
    final l10n = await pumpHelp(tester, const Locale('ar'));
    final word = l10n.helpBookmarksTitle.split(' ').first;
    await tester.enterText(
      find.byKey(const Key('help-search')),
      ArabicText.normalize(word),
    );
    await tester.pumpAndSettle();
    expect(find.text(l10n.helpBookmarksTitle), findsWidgets);
  });

  testWidgets('a search with no match says so, and clearing brings all back', (
    tester,
  ) async {
    final l10n = await pumpHelp(tester, const Locale('en'));
    await tester.enterText(find.byKey(const Key('help-search')), 'zzzz');
    await tester.pumpAndSettle();
    expect(find.text(l10n.helpNoMatch('zzzz')), findsOneWidget);
    expect(find.text(l10n.helpReadingTitle), findsNothing);

    await tester.tap(find.widgetWithText(OutlinedButton, l10n.commonClear));
    await tester.pumpAndSettle();
    expect(find.text(l10n.helpReadingTitle), findsOneWidget);
  });
}
