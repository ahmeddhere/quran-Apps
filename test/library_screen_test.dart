// Maktabada (the Library): one row of Duruus / Muxaadaraat / Fiqh, then the
// day's hadith or dua. Adawaat (its own bottom-nav slot) holds the tools grid
// and the Adhkar card.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:quran_app/core/theme/app_theme.dart';
import 'package:quran_app/features/activity/data/activity_repository_impl.dart';
import 'package:quran_app/features/activity/presentation/activity_provider.dart';
import 'package:quran_app/features/activity/presentation/activity_report_screen.dart';
import 'package:quran_app/features/adkar/domain/adkar.dart';
import 'package:quran_app/features/adkar/domain/adkar_repository.dart';
import 'package:quran_app/features/adkar/presentation/adkar_provider.dart';
import 'package:quran_app/features/hadith/domain/hadith.dart';
import 'package:quran_app/features/hadith/domain/hadith_book.dart';
import 'package:quran_app/features/hadith/presentation/hadith_provider.dart';
import 'package:quran_app/features/tasbih/data/tasbih_repository_impl.dart';
import 'package:quran_app/features/tasbih/presentation/tasbih_provider.dart';
import 'package:quran_app/features/tools/presentation/adawaat_screen.dart';
import 'package:quran_app/features/tools/presentation/tools_screen.dart';
import 'package:quran_app/features/tools/presentation/widgets/adhkar_card.dart';
import 'package:quran_app/features/tools/presentation/widgets/daily_reminder_card.dart';
import 'package:quran_app/l10n/l10n.dart';
import 'package:quran_app/l10n/somali_fallback_localizations.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/fake_hadith_repository.dart';

class _FakeAdkarRepository implements AdkarRepository {
  @override
  Future<List<AdkarCategory>> loadCategories() async => const [];
  @override
  Set<int> getFavoriteCategoryIds() => {};
  @override
  Future<void> setCategoryFavorite(int categoryId, {required bool value}) =>
      Future.value();
  @override
  int getCount(String key) => 0;
  @override
  Future<void> saveCount(String key, int count) => Future.value();
  @override
  Future<void> resetCategoryCounts(int categoryId) => Future.value();
  @override
  bool getShowTranslation() => true;
  @override
  Future<void> setShowTranslation({required bool value}) => Future.value();
}

const _hadithText = 'إِنَّمَا الأَعْمَالُ بِالنِّيَّاتِ';
const _duaText = 'الْحَمْدُ لِلَّهِ الَّذِي أَحْيَانَا';

void main() {
  Future<void> pumpLibrary(
    WidgetTester tester, {
    Size physicalSize = const Size(1080, 2340),
    bool adawaat = false,
  }) async {
    tester.view.physicalSize = physicalSize;
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    final today = DateTime.now();
    String key(int back) {
      final d = DateTime(today.year, today.month, today.day - back);
      return '${d.year.toString().padLeft(4, '0')}-'
          '${d.month.toString().padLeft(2, '0')}-'
          '${d.day.toString().padLeft(2, '0')}';
    }

    // A few real-shaped days of activity, so every report section renders
    // with figures rather than only its empty state.
    SharedPreferences.setMockInitialValues({
      ActivityRepositoryImpl.daysKey:
          '{"${key(0)}":{"q":[1,2,3],"h":{"1":["k1","k2"]},"a":{"1":{"1":2}},"d":[1]},'
          '"${key(1)}":{"q":[4]},"${key(3)}":{"a":{"1":{"1":1}}}}',
      ActivityRepositoryImpl.khatmaKey:
          '{"s":"${key(3)}","p":[1,2,3,4],"c":[{"s":"2026-01-01","e":"2026-02-10"}]}',
    });
    final prefs = await SharedPreferences.getInstance();

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider(
            create: (_) => ActivityProvider(ActivityRepositoryImpl(prefs)),
          ),
          ChangeNotifierProvider(
            create: (_) => TasbihProvider(TasbihRepositoryImpl(prefs)),
          ),
          ChangeNotifierProvider(
            create: (_) => AdkarProvider(
              _FakeAdkarRepository(),
              categories: const [
                AdkarCategory(
                  id: 1,
                  name: 'أذكار الاستيقاظ من النوم',
                  items: [AdkarDhikr(id: 1, text: _duaText)],
                ),
              ],
            ),
          ),
          ChangeNotifierProvider(
            create: (_) => HadithProvider(
              FakeHadithRepository(
                hadiths: const [
                  Hadith(
                    id: 1,
                    bookId: 1,
                    chapterId: 1,
                    hadithNumber: 1,
                    reference: 'Sahih al-Bukhari 1',
                    inBookReference: null,
                    narrator: null,
                    arabicText: _hadithText,
                    translationText: 'Actions are judged by intentions.',
                    grade: null,
                  ),
                ],
              ),
              books: const [
                HadithBook(
                  id: 1,
                  slug: 'bukhari',
                  nameAr: 'صحيح البخاري',
                  nameEn: 'Sahih al-Bukhari',
                  sortOrder: 1,
                ),
              ],
            ),
          ),
        ],
        child: MaterialApp(
          theme: AppTheme.light,
          locale: const Locale('so'),
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: const [
            ...AppLocalizations.localizationsDelegates,
            ...somaliFallbackDelegates,
          ],
          home: adawaat
              ? AdawaatScreen(onSwitchDestination: (_) {})
              : ToolsScreen(
                  currentPage: 1,
                  translationActive: false,
                  onToggleTranslation: () {},
                  memorizeActive: false,
                  onToggleMemorize: () {},
                  onSwitchDestination: (_) {},
                ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('shows the Library row and the day\'s reminder', (tester) async {
    await pumpLibrary(tester);

    expect(find.text('Maktabada'), findsWidgets);
    expect(find.text('Duruus'), findsOneWidget);
    expect(find.text('Muxaadaraat'), findsOneWidget);
    expect(find.text('Fiqh'), findsOneWidget);
    expect(find.text('Warbixin'), findsNothing);
    expect(find.text('Thaakiratal Yowm'), findsOneWidget);

    // The three entries share one row.
    final lessons = tester.getCenter(find.text('Duruus'));
    final lectures = tester.getCenter(find.text('Muxaadaraat'));
    final fiqh = tester.getCenter(find.text('Fiqh'));
    expect(lectures.dy, moreOrLessEquals(lessons.dy));
    expect(fiqh.dy, moreOrLessEquals(lessons.dy));

    final reminder = find.descendant(
      of: find.byType(DailyReminderCard),
      matching: find.byWidgetPredicate(
        (w) => w is Text && (w.data == _hadithText || w.data == _duaText),
      ),
    );
    expect(reminder, findsOneWidget);

    // The pick is remembered, so the next opening can avoid it.
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getStringList('daily_reminder_recent'), hasLength(1));
  });

  testWidgets('the reminder fits a small phone', (tester) async {
    // 360 × 640 logical — a small phone.
    await pumpLibrary(tester, physicalSize: const Size(1080, 1920));

    expect(find.byType(DailyReminderCard), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Adawaat holds the Adhkar card but no longer the reminder', (
    tester,
  ) async {
    await pumpLibrary(
      tester,
      physicalSize: const Size(1080, 1920),
      adawaat: true,
    );

    expect(find.byType(AdhkarCard), findsOneWidget);
    expect(find.text('Subaxa'), findsOneWidget);
    expect(find.text('Fiidka'), findsOneWidget);
    expect(find.byType(DailyReminderCard), findsNothing);
    expect(find.text('Thaakiratal Yowm'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Adawaat holds the former Tools grid', (tester) async {
    await pumpLibrary(tester, adawaat: true);

    final l10n = AppLocalizations.of(
      tester.element(find.byType(Scaffold).last),
    )!;
    expect(find.text(l10n.tasbihTitle), findsOneWidget);
    expect(find.text(l10n.adkarTitle), findsOneWidget);
    expect(find.text(l10n.calendarTitle), findsOneWidget);
    expect(find.text(l10n.qiblaLabel), findsOneWidget);
    expect(find.text('Warbixin'), findsOneWidget);
  });

  testWidgets('Reports opens the Activity Report; every tab renders', (
    tester,
  ) async {
    // A small phone, so a section that overflows is caught.
    await pumpLibrary(
      tester,
      physicalSize: const Size(1080, 1920),
      adawaat: true,
    );

    await tester.tap(find.text('Warbixin'));
    await tester.pumpAndSettle();
    expect(find.byType(ActivityReportScreen), findsOneWidget);

    final l10n = AppLocalizations.of(
      tester.element(find.byType(ActivityReportScreen)),
    )!;
    for (final tab in [
      l10n.activityTabOverview,
      l10n.activityTabQuran,
      l10n.activityTabKhatma,
      l10n.activityTabRoutines,
      l10n.activityTabHadith,
      l10n.activityTabAdkar,
      l10n.activityTabTasbih,
    ]) {
      await tester.tap(find.widgetWithText(Tab, tab));
      await tester.pumpAndSettle();
      if (tab == l10n.activityTabKhatma) {
        // Recorded figures, not placeholders: 4 of the 604 pages read.
        expect(find.textContaining('604'), findsWidgets);
      }
      // Scroll the whole tab through, building every section.
      await tester.fling(
        find.byType(ListView).hitTestable().first,
        const Offset(0, -3000),
        3000,
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: tab);
    }

    // Switching period re-renders without error.
    await tester.fling(
      find.byType(ListView).hitTestable().first,
      const Offset(0, 3000),
      3000,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text(l10n.activityPeriodMonth));
    await tester.pumpAndSettle();
    await tester.tap(find.text(l10n.activityPeriodDay));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}
