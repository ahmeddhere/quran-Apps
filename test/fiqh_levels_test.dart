// Fiqh al-Shafi'i shows its four stages as separate cards, and tapping a
// stage opens that stage's books alone — no stage's list shows another's
// books.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_app/core/theme/app_theme.dart';
import 'package:quran_app/features/fiqh/domain/fiqh_level.dart';
import 'package:quran_app/features/fiqh/presentation/fiqh_screen.dart';
import 'package:quran_app/l10n/l10n.dart';
import 'package:quran_app/l10n/somali_fallback_localizations.dart';

void main() {
  const soTitles = ['Heerka 1', 'Heerka 2', 'Heerka 3', 'Heerka 4'];
  const soNames = [
    'Marxaladda Bilowga',
    'Marxaladda Dhexe',
    'Marxaladda Xeeldheerayaasha',
    'Marxaladda Culimada iyo Muftiyada',
  ];

  Future<void> pumpFiqh(WidgetTester tester, {Locale? locale}) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.5;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        locale: locale ?? const Locale('so'),
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: const [
          ...AppLocalizations.localizationsDelegates,
          ...somaliFallbackDelegates,
        ],
        home: FiqhScreen(onSwitchDestination: (_) {}),
      ),
    );
    await tester.pumpAndSettle();
  }

  test('the curriculum is the four stages, in order', () {
    expect(FiqhLevel.all.map((l) => l.books), [
      ['سفينة النجاة', 'مقدمة الحضرمية', 'متن أبي شجاع'],
      [
        'فتح القريب المجيب',
        'الياقوت النفيس',
        'عمدة السالك وعدة الناسك',
        'كفاية الأخيار في حل غاية الاختصار',
      ],
      [
        'منهاج الطالبين — (حفظاً أو قراءة بضبط)',
        'كنز الراغبين',
        'مغني المحتاج',
      ],
      [
        'تحفة المحتاج — (ابن حجر الهيتمي)',
        'روضة الطالبين وعمدة المفتين — (للإمام النووي)',
        'المجموع شرح المهذب — (للإمام النووي)',
      ],
    ]);
  });

  testWidgets('shows every stage as a separate card', (tester) async {
    await pumpFiqh(tester);

    expect(find.text("Fiqh al-Shafi'i"), findsOneWidget);
    for (final (index, title) in soTitles.indexed) {
      await tester.scrollUntilVisible(find.text(title), 100);
      expect(find.text(title), findsOneWidget);
      expect(find.text(soNames[index]), findsOneWidget);
    }
    // One short line per stage: no book count, no chevrons.
    expect(find.textContaining('kitaab'), findsNothing);
    expect(find.byIcon(Icons.chevron_right), findsNothing);
    // No book is listed until a stage is opened.
    expect(find.text(FiqhLevel.all.first.books.first), findsNothing);
  });

  for (final (index, level) in FiqhLevel.all.indexed) {
    testWidgets('stage ${level.number} opens only its own books', (
      tester,
    ) async {
      await pumpFiqh(tester);
      final card = find.text(soTitles[index]);
      await tester.scrollUntilVisible(card, 100);
      await tester.tap(card);
      await tester.pumpAndSettle();

      for (final book in level.books) {
        await tester.scrollUntilVisible(find.text(book), 100);
        expect(find.text(book), findsOneWidget);
      }
      for (final other in FiqhLevel.all.where((l) => l != level)) {
        for (final book in other.books) {
          expect(find.text(book), findsNothing);
        }
      }

      // A book with no bundled text says so when tapped (Kanz al-Raghibin).
      if (level.number == 3) {
        await tester.tap(find.text('كنز الراغبين'));
        await tester.pump();
        expect(find.byType(SnackBar), findsOneWidget);
      }
    });
  }

  testWidgets('stage names read in Arabic', (tester) async {
    await pumpFiqh(tester, locale: const Locale('ar'));

    // The app bar and the nav's selected pill both carry it.
    expect(find.text('فقه الشافعي'), findsWidgets);
    for (final title in const [
      'المستوى 1',
      'المستوى 2',
      'المستوى 3',
      'المستوى 4',
    ]) {
      await tester.scrollUntilVisible(find.text(title), 100);
      expect(find.text(title), findsOneWidget);
    }
  });
}
