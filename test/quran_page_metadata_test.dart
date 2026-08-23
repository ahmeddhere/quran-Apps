// The fixed metadata margins around every Mushaf page: Surah name top-left,
// Juz' top-right, page number in the bottom margin (right on odd pages, left
// on even ones), all read from the shipped database and never overlapping the
// page itself.

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:quran_app/core/constants/mushaf.dart';
import 'package:quran_app/core/theme/app_theme.dart';
import 'package:quran_app/features/bookmarks/presentation/bookmark_provider.dart';
import 'package:quran_app/features/quran/data/mushaf_page_store.dart';
import 'package:quran_app/features/quran/data/quran_database_data_source.dart';
import 'package:quran_app/features/quran/data/quran_metadata_repository_impl.dart';
import 'package:quran_app/features/quran/domain/quran_metadata_repository.dart';
import 'package:quran_app/features/quran/presentation/quran_reader_screen.dart';
import 'package:quran_app/features/quran/presentation/widgets/mushaf_binding_rules.dart';
import 'package:quran_app/features/quran/presentation/widgets/mushaf_page_surface.dart';
import 'package:quran_app/features/quran/presentation/widgets/quran_page_metadata.dart';
import 'package:quran_app/features/reading_progress/data/reading_progress_repository_impl.dart';
import 'package:quran_app/features/reading_progress/presentation/reading_progress_provider.dart';
import 'package:quran_app/features/settings/data/settings_repository_impl.dart';
import 'package:quran_app/features/settings/domain/settings_repository.dart';
import 'package:quran_app/features/settings/presentation/theme_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'support/fake_bookmark_repository.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Database db;
  late QuranMetadataRepositoryImpl repository;

  setUpAll(() async {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    db = await databaseFactory.openDatabase(
      File('assets/quran.db').absolute.path,
      options: OpenDatabaseOptions(readOnly: true),
    );
    repository = QuranMetadataRepositoryImpl(QuranDatabaseDataSource(db));
    await repository.load();
  });

  tearDownAll(() async => db.close());

  Future<void> pumpReader(
    WidgetTester tester, {
    required int initialPage,
  }) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          Provider<QuranMetadataRepository>.value(value: repository),
          // The reader asks this for the shape of every page it lays out.
          // Rendering one needs an app support directory to cache into, which
          // `flutter test` has no platform channel behind — so the store here
          // renders nothing and every page reports the Mushaf's natural shape.
          ChangeNotifierProvider<MushafPageStore>.value(
            value: MushafPageStore.unavailable(),
          ),
          ChangeNotifierProvider(
            create: (_) => ReadingProgressProvider(
              ReadingProgressRepositoryImpl(prefs),
              initialPage: Mushaf.firstPage,
            ),
          ),
          ChangeNotifierProvider(
            create: (_) => BookmarkProvider(FakeBookmarkRepository()),
          ),
          ChangeNotifierProvider(
            create: (_) => ThemeProvider(
              SettingsRepositoryImpl(prefs),
              initialMode: AppThemeMode.system,
            ),
          ),
        ],
        child: MaterialApp(
          theme: AppTheme.light,
          darkTheme: AppTheme.dark,
          home: QuranReaderScreen(
            key: ValueKey('reader-$initialPage'),
            initialPage: initialPage,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  /// The metadata frame of one page. Neighbouring pages are kept alive by the
  /// PageView, so every lookup below is scoped to a single page — and to this
  /// frame rather than the whole screen, keeping the top bar's own Surah
  /// caption out of the results.
  Finder frame(int page) => find.byWidgetPredicate(
    (widget) => widget is QuranPageMetadata && widget.pageNumber == page,
  );

  Finder within(int page, Finder matching) =>
      find.descendant(of: frame(page), matching: matching);

  Rect rectOf(WidgetTester tester, int page, Finder matching) =>
      tester.getRect(within(page, matching));

  /// The whole metadata frame, page and margins together.
  Rect frameRectOf(WidgetTester tester, int page) =>
      tester.getRect(frame(page));

  Finder surahNameOn(int page) =>
      within(page, find.text(repository.getSurahForPage(page).arabicName));

  Finder juzLabelOn(int page) =>
      within(page, find.text("Juz' ${repository.getPage(page).juzNumber}"));

  Finder pageNumberOn(int page) => within(page, find.text('$page'));

  /// The window the margins leave the page: the box the scan is seen through,
  /// which is what the margins must clear. Not the scan itself — in landscape the
  /// page is drawn taller than its window and scrolls inside it, so the scan's own
  /// box runs off past both margins by design.
  final Finder pageWindow = find.byType(MushafPageSurface);

  // ---- content ------------------------------------------------------------

  testWidgets('every page carries its Surah, Juz and page number', (
    tester,
  ) async {
    // A spread of pages: first, last, and Juz'/Surah boundaries in between.
    for (final page in [1, 2, 22, 293, 440, 603, 604]) {
      await pumpReader(tester, initialPage: page);
      expect(surahNameOn(page), findsOneWidget, reason: 'surah on $page');
      expect(juzLabelOn(page), findsOneWidget, reason: "juz' on $page");
      expect(pageNumberOn(page), findsOneWidget, reason: 'number on $page');
    }
  });

  testWidgets('the values come from the database, not the page index', (
    tester,
  ) async {
    // Page 293 opens Al-Kahf in Juz' 15 — neither derivable from the number.
    await pumpReader(tester, initialPage: 293);
    expect(
      find.descendant(of: frame(293), matching: find.text('الكهف')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: frame(293), matching: find.text("Juz' 15")),
      findsOneWidget,
    );
  });

  testWidgets('the metadata follows the reader onto the next page', (
    tester,
  ) async {
    await pumpReader(tester, initialPage: 21); // last page of Juz' 1
    expect(juzLabelOn(21), findsOneWidget);

    await tester.drag(find.byType(PageView), const Offset(600, 0));
    await tester.pumpAndSettle();

    expect(pageNumberOn(22), findsOneWidget);
    expect(
      find.descendant(of: frame(22), matching: find.text("Juz' 2")),
      findsOneWidget,
      reason: "page 22 opens Juz' 2",
    );
  });

  // ---- placement ----------------------------------------------------------

  testWidgets('Surah sits top-left and Juz top-right, above the page', (
    tester,
  ) async {
    const page = 50;
    await pumpReader(tester, initialPage: page);

    final frameRect = frameRectOf(tester, page);
    final surah = rectOf(tester, page, surahNameOn(page));
    final juz = rectOf(tester, page, juzLabelOn(page));
    final window = rectOf(tester, page, pageWindow);

    expect(surah.left, lessThan(frameRect.center.dx), reason: 'surah on left');
    expect(juz.right, greaterThan(frameRect.center.dx), reason: 'juz on right');
    expect(surah.right, lessThan(juz.left), reason: 'labels must not collide');

    // Both sit in the top margin, clear of the page.
    expect(surah.bottom, lessThanOrEqualTo(window.top));
    expect(juz.bottom, lessThanOrEqualTo(window.top));
    expect(surah.top, greaterThanOrEqualTo(frameRect.top));
  });

  testWidgets('the page number sits bottom-right on an odd page', (
    tester,
  ) async {
    const page = 101;
    await pumpReader(tester, initialPage: page);

    final frameRect = frameRectOf(tester, page);
    final number = rectOf(tester, page, pageNumberOn(page));
    final window = rectOf(tester, page, pageWindow);

    expect(number.left, greaterThan(frameRect.center.dx));
    expect(number.top, greaterThanOrEqualTo(window.bottom));
    expect(number.bottom, lessThanOrEqualTo(frameRect.bottom));
  });

  testWidgets('the page number sits bottom-left on an even page', (
    tester,
  ) async {
    const page = 102;
    await pumpReader(tester, initialPage: page);

    final frameRect = frameRectOf(tester, page);
    final number = rectOf(tester, page, pageNumberOn(page));
    final window = rectOf(tester, page, pageWindow);

    expect(number.right, lessThan(frameRect.center.dx));
    expect(number.top, greaterThanOrEqualTo(window.bottom));
  });

  testWidgets('the margins are identical from page to page', (tester) async {
    await pumpReader(tester, initialPage: 100);
    final firstWindow = rectOf(tester, 100, pageWindow);
    final firstNumber = rectOf(tester, 100, pageNumberOn(100));
    final firstSurah = rectOf(tester, 100, surahNameOn(100));

    await tester.drag(find.byType(PageView), const Offset(600, 0));
    await tester.pumpAndSettle();

    // The page keeps exactly the same box, and the metadata the same rows —
    // only the folio's side alternates.
    expect(rectOf(tester, 101, pageWindow), firstWindow);
    expect(rectOf(tester, 101, surahNameOn(101)).top, firstSurah.top);
    final number = rectOf(tester, 101, pageNumberOn(101));
    expect(number.top, firstNumber.top);
    expect(number.height, firstNumber.height);
  });

  // ---- binding rules ------------------------------------------------------

  testWidgets('the binding rules span the leaf and travel with it', (
    tester,
  ) async {
    Finder rulesOn(int page) => within(page, find.byType(MushafBindingRules));

    await pumpReader(tester, initialPage: 100);
    expect(rulesOn(100), findsOneWidget);
    // The leaf is ruled edge to edge, bands included — the rules are the sheet
    // itself, not decoration on the scan in the middle of it.
    expect(tester.getRect(rulesOn(100)), frameRectOf(tester, 100));
    expect(
      tester.widget<MushafBindingRules>(rulesOn(100)).pageNumber,
      100,
      reason: 'the ruling reads the page it is printed on',
    );

    await tester.drag(find.byType(PageView), const Offset(600, 0));
    await tester.pumpAndSettle();

    // The turn hands the ruling over with the leaf, so the divider swaps to
    // the other edge without the reader doing anything else.
    expect(rulesOn(101), findsOneWidget);
    expect(tester.widget<MushafBindingRules>(rulesOn(101)).pageNumber, 101);
    expect(MushafBindingRules.isRightPageFor(100), isFalse);
    expect(MushafBindingRules.isRightPageFor(101), isTrue);
  });

  // ---- responsiveness -----------------------------------------------------

  testWidgets('placement holds on a small phone and on a tablet', (
    tester,
  ) async {
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    tester.view.devicePixelRatio = 1;

    for (final size in [const Size(320, 480), const Size(1280, 1600)]) {
      tester.view.physicalSize = size;
      for (final page in [7, 8]) {
        await pumpReader(tester, initialPage: page);

        final frameRect = frameRectOf(tester, page);
        final surah = rectOf(tester, page, surahNameOn(page));
        final juz = rectOf(tester, page, juzLabelOn(page));
        final number = rectOf(tester, page, pageNumberOn(page));
        final window = rectOf(tester, page, pageWindow);

        expect(surah.left, lessThan(juz.left), reason: 'surah left at $size');
        expect(
          surah.bottom,
          lessThanOrEqualTo(window.top),
          reason: 'header overlaps the page at $size',
        );
        expect(
          number.top,
          greaterThanOrEqualTo(window.bottom),
          reason: 'footer overlaps the page at $size',
        );
        expect(
          page.isOdd
              ? number.left > frameRect.center.dx
              : number.right < frameRect.center.dx,
          isTrue,
          reason: 'page $page folio on the wrong side at $size',
        );
        // The margins stay margins: they never eat the page.
        expect(window.height, greaterThan(frameRect.height * 0.8));
      }
    }
  });

  testWidgets('the footer clears the system gesture bar', (tester) async {
    // FakeViewPadding is in physical pixels; at ratio 1 they are logical too.
    tester.view.devicePixelRatio = 1;
    tester.view.viewPadding = const FakeViewPadding(bottom: 48);
    tester.view.padding = const FakeViewPadding(bottom: 48);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetViewPadding);
    addTearDown(tester.view.resetPadding);

    const page = 30;
    await pumpReader(tester, initialPage: page);

    final frameRect = frameRectOf(tester, page);
    final number = rectOf(tester, page, pageNumberOn(page));
    expect(number.bottom, lessThanOrEqualTo(frameRect.bottom - 48));
  });
}
