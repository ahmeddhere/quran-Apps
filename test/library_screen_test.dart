// Maktabada (the Library, the bottom nav's former Tools destination): one
// row of Duruus / Muxaadaraat / Adawaat, with the old tools grid moved under
// Adawaat, and the day's hadith or dua filling the rest of the page.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:quran_app/core/theme/app_theme.dart';
import 'package:quran_app/features/adkar/domain/adkar.dart';
import 'package:quran_app/features/adkar/domain/adkar_repository.dart';
import 'package:quran_app/features/adkar/presentation/adkar_provider.dart';
import 'package:quran_app/features/hadith/domain/hadith.dart';
import 'package:quran_app/features/hadith/domain/hadith_book.dart';
import 'package:quran_app/features/hadith/presentation/hadith_provider.dart';
import 'package:quran_app/features/tools/presentation/tools_screen.dart';
import 'package:quran_app/features/tools/presentation/widgets/adhkar_card.dart';
import 'package:quran_app/features/tools/presentation/widgets/daily_reminder_card.dart';
import 'package:quran_app/l10n/l10n.dart';
import 'package:quran_app/l10n/somali_fallback_localizations.dart';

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
  }) async {
    tester.view.physicalSize = physicalSize;
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      MultiProvider(
        providers: [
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
          home: ToolsScreen(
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
    expect(find.text('Adawaat'), findsOneWidget);
    expect(find.text('Thaakiratal Yowm'), findsOneWidget);

    // The three entries share one row.
    final lessons = tester.getCenter(find.text('Duruus'));
    final lectures = tester.getCenter(find.text('Muxaadaraat'));
    final tools = tester.getCenter(find.text('Adawaat'));
    expect(lectures.dy, moreOrLessEquals(lessons.dy));
    expect(tools.dy, moreOrLessEquals(lessons.dy));

    final reminder = find.descendant(
      of: find.byType(DailyReminderCard),
      matching: find.byWidgetPredicate(
        (w) => w is Text && (w.data == _hadithText || w.data == _duaText),
      ),
    );
    expect(reminder, findsOneWidget);
  });

  testWidgets('holds the Adhkar card, and fits a small phone', (tester) async {
    // 360 × 640 logical — a small phone.
    await pumpLibrary(tester, physicalSize: const Size(1080, 1920));

    expect(find.byType(AdhkarCard), findsOneWidget);
    expect(find.text('Subaxa'), findsOneWidget);
    expect(find.text('Fiidka'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Adawaat holds the former Tools grid', (tester) async {
    await pumpLibrary(tester);

    await tester.tap(find.text('Adawaat'));
    await tester.pumpAndSettle();

    final l10n = AppLocalizations.of(
      tester.element(find.byType(Scaffold).last),
    )!;
    expect(find.text(l10n.tasbihTitle), findsOneWidget);
    expect(find.text(l10n.adkarTitle), findsOneWidget);
    expect(find.text(l10n.calendarTitle), findsOneWidget);
    expect(find.text(l10n.qiblaLabel), findsOneWidget);
  });
}
