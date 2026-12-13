// Hadith bookmarks and search history on screen: the reader's bookmark
// button, the Bookmarks list it fills, and the recent searches the search
// screen shows before anything is typed.

import 'package:flutter/material.dart';
import 'package:flutter_remix/flutter_remix.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:quran_app/features/hadith/data/hadith_search_history.dart';
import 'package:quran_app/features/hadith/domain/hadith.dart';
import 'package:quran_app/features/hadith/domain/hadith_book.dart';
import 'package:quran_app/features/hadith/domain/hadith_bookmark_repository.dart';
import 'package:quran_app/features/hadith/domain/hadith_chapter.dart';
import 'package:quran_app/features/hadith/presentation/hadith_bookmark_provider.dart';
import 'package:quran_app/features/hadith/presentation/hadith_bookmarks_screen.dart';
import 'package:quran_app/features/hadith/presentation/hadith_page.dart';
import 'package:quran_app/features/hadith/presentation/hadith_provider.dart';
import 'package:quran_app/features/hadith/presentation/hadith_search_screen.dart';
import 'package:quran_app/features/hadith/presentation/widgets/hadith_bottom_nav.dart';
import 'package:quran_app/features/hadith/presentation/widgets/hadith_list_tile.dart';
import 'package:quran_app/features/quran/presentation/widgets/reader_top_bar.dart';
import 'package:quran_app/features/settings/presentation/widgets/app_bar_theme_toggle.dart';
import 'package:quran_app/l10n/l10n.dart';
import 'package:quran_app/l10n/somali_fallback_localizations.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/fake_hadith_repository.dart';

class _MemoryBookmarks implements HadithBookmarkRepository {
  final list = <HadithBookmark>[];

  @override
  Future<List<HadithBookmark>> getBookmarks() async => List.of(list);

  @override
  Future<void> addBookmark({required int hadithId, String? hadithKey}) async {
    if (list.any((b) => b.hadithId == hadithId)) return;
    list.insert(0, HadithBookmark(hadithId: hadithId, createdAt: DateTime(0)));
  }

  @override
  Future<bool> removeBookmark(int hadithId) async {
    final before = list.length;
    list.removeWhere((b) => b.hadithId == hadithId);
    return list.length < before;
  }
}

void main() {
  const book = HadithBook(
    id: 1,
    slug: 'bukhari',
    nameAr: 'صحيح البخاري',
    nameEn: 'Sahih al-Bukhari',
    sortOrder: 1,
  );
  const chapter = HadithChapter(
    id: 10,
    bookId: 1,
    chapterNumber: 1,
    titleAr: 'كتاب بدء الوحى',
    titleEn: 'Revelation',
  );
  const hadith = Hadith(
    id: 100,
    bookId: 1,
    chapterId: 10,
    hadithNumber: 1,
    reference: 'Sahih al-Bukhari 1',
    inBookReference: 'Book 1, Hadith 1',
    narrator: "'Umar bin Al-Khattab",
    arabicText: 'إنما الأعمال بالنيات',
    translationText: 'Actions are judged by intentions.',
    grade: null,
  );

  late _MemoryBookmarks stored;
  late SharedPreferences prefs;

  setUp(() async {
    stored = _MemoryBookmarks();
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
  });

  Future<void> pump(WidgetTester tester, Widget home) async {
    final repo = FakeHadithRepository(
      books: const [book],
      chapters: const [chapter],
      hadiths: const [hadith],
    );
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider(
            create: (_) => HadithProvider(repo, books: const [book]),
          ),
          ChangeNotifierProvider(
            create: (_) => HadithBookmarkProvider(stored, repo),
          ),
          ChangeNotifierProvider(create: (_) => HadithSearchHistory(prefs)),
        ],
        child: MaterialApp(
          locale: const Locale('en'),
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: const [
            ...AppLocalizations.localizationsDelegates,
            ...somaliFallbackDelegates,
          ],
          home: home,
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('the reader bookmarks a hadith; the list shows and removes it', (
    tester,
  ) async {
    await pump(
      tester,
      HadithPage(
        book: book,
        initialHadithId: hadith.id,
        onSwitchDestination: (_) {},
      ),
    );
    await tester.tap(find.byTooltip('Add bookmark'));
    await tester.pumpAndSettle();
    expect(stored.list.single.hadithId, hadith.id, reason: 'saved');
    expect(find.byIcon(FlutterRemix.bookmark_fill), findsOneWidget);

    await pump(tester, HadithBookmarksScreen(onSwitchDestination: (_) {}));
    expect(find.textContaining(hadith.arabicText), findsOneWidget);

    await tester.tap(find.byTooltip('Remove bookmark'));
    await tester.pumpAndSettle();
    expect(stored.list, isEmpty);
    expect(find.text('No saved hadiths yet'), findsOneWidget);
  });

  testWidgets('the reader\'s top bar: globe and bookmark left, search between, '
      'searching in place', (tester) async {
    await pump(
      tester,
      HadithPage(
        book: book,
        initialHadithId: hadith.id,
        onSwitchDestination: (_) {},
      ),
    );
    double x(Finder finder) => tester.getCenter(finder).dx;
    final pill = find.byType(ReaderSearchPill);
    final globe = x(find.byIcon(FlutterRemix.global_line));
    final bookmark = x(find.byTooltip('Add bookmark'));
    expect(globe, lessThan(bookmark));
    expect(bookmark, lessThan(x(pill)));
    expect(x(pill), lessThan(x(find.byType(AppBarThemeToggle))));

    await tester.tap(pill);
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '1');
    await tester.pump(const Duration(milliseconds: 350));
    await tester.pumpAndSettle();
    expect(find.byType(HadithListTile), findsOneWidget);

    await tester.tap(find.byType(HadithListTile));
    await tester.pumpAndSettle();
    expect(find.byType(TextField), findsNothing);
    expect(pill, findsOneWidget);

    // Back ends the search, not the reader.
    await tester.tap(pill);
    await tester.pumpAndSettle();
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byType(HadithPage), findsOneWidget);
    expect(pill, findsOneWidget);
  });

  testWidgets('the reader\'s bottom bar opens the saved hadiths', (
    tester,
  ) async {
    await pump(
      tester,
      HadithPage(
        book: book,
        initialHadithId: hadith.id,
        onSwitchDestination: (_) {},
      ),
    );
    await tester.tap(find.byTooltip('Add bookmark'));
    await tester.pumpAndSettle();

    final barButton = find.descendant(
      of: find.byType(HadithBottomNav),
      matching: find.byIcon(FlutterRemix.bookmark_line),
    );
    expect(barButton, findsOneWidget, reason: 'in the bottom bar');
    await tester.tap(barButton);
    await tester.pumpAndSettle();

    expect(find.byType(HadithBookmarksScreen), findsOneWidget);
    expect(find.text(book.nameAr), findsOneWidget);
    // The bar comes along, with Bookmarks lit.
    final bar = tester.widget<HadithBottomNav>(
      find.byType(HadithBottomNav).last,
    );
    expect(bar.selected, HadithDestination.bookmarks);
  });

  testWidgets('from Saved, Books goes back to the hadith being read', (
    tester,
  ) async {
    await pump(
      tester,
      HadithPage(
        book: book,
        initialHadithId: hadith.id,
        onSwitchDestination: (_) {},
      ),
    );
    await tester.tap(
      find.descendant(
        of: find.byType(HadithBottomNav),
        matching: find.byIcon(FlutterRemix.bookmark_line),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(HadithBookmarksScreen), findsOneWidget);

    await tester.tap(
      find
          .descendant(
            of: find.byType(HadithBottomNav),
            matching: find.byIcon(FlutterRemix.book_2_line),
          )
          .last,
    );
    await tester.pumpAndSettle();

    expect(find.byType(HadithBookmarksScreen), findsNothing);
    expect(
      find.byType(HadithPage),
      findsOneWidget,
      reason: 'back on the reader, not a chapter list',
    );
    expect(
      find.textContaining('إنما الأعمال', findRichText: true),
      findsWidgets,
    );
  });

  testWidgets('the Bookmarks page: grouped by book, Clear all and Undo', (
    tester,
  ) async {
    await stored.addBookmark(hadithId: hadith.id);
    await pump(tester, HadithBookmarksScreen(onSwitchDestination: (_) {}));
    expect(find.text(book.nameAr), findsOneWidget, reason: 'section header');
    expect(find.textContaining(hadith.arabicText), findsOneWidget);
    expect(
      find.text('Clear all'),
      findsNothing,
      reason: 'as on the Quran page, only with more than one',
    );

    // Swipe away, as on the Quran page.
    await tester.drag(
      find.textContaining(hadith.arabicText),
      const Offset(-600, 0),
    );
    await tester.pumpAndSettle();
    expect(stored.list, isEmpty);
    expect(find.text('No saved hadiths yet'), findsOneWidget);
  });

  test('Clear all, then Undo, puts every bookmark back in order', () async {
    const second = Hadith(
      id: 101,
      bookId: 1,
      chapterId: 10,
      hadithNumber: 2,
      reference: 'Sahih al-Bukhari 2',
      inBookReference: 'Book 1, Hadith 2',
      narrator: null,
      arabicText: 'نص',
      translationText: null,
      grade: null,
    );
    final provider = HadithBookmarkProvider(
      stored,
      FakeHadithRepository(
        books: const [book],
        chapters: const [chapter],
        hadiths: const [hadith, second],
      ),
    );
    await Future<void>.delayed(Duration.zero);
    await provider.toggle(hadith);
    await provider.toggle(second);
    final saved = await provider.hadiths();
    expect(saved.map((h) => h.id), [101, 100]);

    await provider.clearAll();
    expect(provider.bookmarks, isEmpty);
    expect(stored.list, isEmpty);

    await provider.restore(saved);
    expect((await provider.hadiths()).map((h) => h.id), [101, 100]);
  });

  testWidgets('searches are remembered, searched again, and cleared', (
    tester,
  ) async {
    await pump(tester, HadithSearchScreen(onSwitchDestination: (_) {}));
    expect(find.text('Recent searches'), findsNothing, reason: 'none yet');

    await tester.enterText(find.byType(TextField), 'intentions');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pumpAndSettle();
    expect(prefs.getStringList(HadithSearchHistory.prefsKey), ['intentions']);

    await tester.enterText(find.byType(TextField), '');
    await tester.pumpAndSettle();
    expect(find.text('Recent searches'), findsOneWidget);

    await tester.tap(find.text('intentions'));
    await tester.pumpAndSettle();
    expect(find.textContaining(hadith.arabicText), findsOneWidget);

    await tester.enterText(find.byType(TextField), '');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Clear all'));
    await tester.pumpAndSettle();
    expect(find.text('Recent searches'), findsNothing);
    expect(prefs.getStringList(HadithSearchHistory.prefsKey), isEmpty);
  });
}
