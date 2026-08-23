// Reader behaviour: RTL navigation with the page sequence intact (1 -> 604),
// the "page n" indicator, a grey bar with no arrow controls, and the overflow
// menu's Search / Go To Page / Bookmarks / Dark Mode actions.

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:quran_app/core/constants/mushaf.dart';
import 'package:quran_app/core/theme/app_theme.dart';
import 'package:quran_app/core/theme/mushaf_colors.dart';
import 'package:quran_app/features/audio/presentation/reciter_provider.dart';
import 'package:quran_app/features/bookmarks/presentation/bookmark_provider.dart';
import 'package:quran_app/features/quran/data/mushaf_page_store.dart';
import 'package:quran_app/features/quran/data/quran_database_data_source.dart';
import 'package:quran_app/features/quran/data/quran_metadata_repository_impl.dart';
import 'package:quran_app/features/quran/domain/quran_metadata_repository.dart';
import 'package:quran_app/features/quran/domain/surah.dart';
import 'package:quran_app/features/quran/presentation/quran_reader_screen.dart';
import 'package:quran_app/features/quran/presentation/widgets/go_to_page_dialog.dart';
import 'package:quran_app/features/quran/presentation/widgets/quran_page_image.dart';
import 'package:quran_app/features/quran/presentation/widgets/quran_search_results.dart';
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

  /// Comfortably more than half the 800px test viewport, so the PageView
  /// always settles onto the neighbouring page rather than snapping back.
  const double swipeDistance = 600;

  late Database db;
  late QuranMetadataRepositoryImpl metadataRepository;
  late SharedPreferences prefs;
  late FakeBookmarkRepository bookmarks;

  setUpAll(() async {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    db = await databaseFactory.openDatabase(
      File('assets/quran.db').absolute.path,
      options: OpenDatabaseOptions(readOnly: true),
    );
    metadataRepository = QuranMetadataRepositoryImpl(
      QuranDatabaseDataSource(db),
    );
    await metadataRepository.load();
    // Warm the search index here, with real async available: inside
    // testWidgets the FakeAsync zone would never let the ffi read complete.
    await metadataRepository.searchAyahs('الله', limit: 1);
  });

  tearDownAll(() async => db.close());

  Future<void> pumpReader(
    WidgetTester tester, {
    required int initialPage,
  }) async {
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
    bookmarks = FakeBookmarkRepository();

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          Provider<QuranMetadataRepository>.value(value: metadataRepository),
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
          ChangeNotifierProvider(create: (_) => BookmarkProvider(bookmarks)),
          ChangeNotifierProvider(
            create: (_) => ThemeProvider(
              SettingsRepositoryImpl(prefs),
              initialMode: AppThemeMode.system,
            ),
          ),
          ChangeNotifierProvider(
            create: (_) => ReciterProvider(SettingsRepositoryImpl(prefs)),
          ),
        ],
        child: Consumer<ThemeProvider>(
          builder: (context, theme, _) => MaterialApp(
            themeMode: theme.themeMode,
            theme: AppTheme.light,
            darkTheme: AppTheme.dark,
            // Distinct key per starting page: without it a second pumpWidget
            // in the same test would reuse the State and skip initState.
            home: QuranReaderScreen(
              key: ValueKey('reader-$initialPage'),
              initialPage: initialPage,
            ),
          ),
        ),
      ),
    );
    await tester.pump();
  }

  Future<void> swipeRight(WidgetTester tester) async {
    await tester.drag(find.byType(PageView), const Offset(swipeDistance, 0));
    await tester.pumpAndSettle();
  }

  Future<void> swipeLeft(WidgetTester tester) async {
    await tester.drag(find.byType(PageView), const Offset(-swipeDistance, 0));
    await tester.pumpAndSettle();
  }

  Future<void> openMenu(WidgetTester tester) async {
    await tester.tap(find.byIcon(Icons.more_vert));
    await tester.pumpAndSettle();
  }

  /// Taps a row of the open menu, scrolling the sheet to it first.
  ///
  /// The sheet is capped at a fraction of the screen and scrolls when its rows
  /// do not all fit, which on this viewport the lower ones do not.
  Future<void> tapMenuRow(WidgetTester tester, String label) async {
    await tester.ensureVisible(find.text(label));
    await tester.pumpAndSettle();
    await tester.tap(find.text(label));
    await tester.pumpAndSettle();
  }

  /// The Material that paints the open menu sheet.
  Finder menuSurfaceFinder() => find
      .descendant(of: find.byType(BottomSheet), matching: find.byType(Material))
      .first;

  Material menuSurface(WidgetTester tester) =>
      tester.widget<Material>(menuSurfaceFinder());

  // ---- indicator & chrome ------------------------------------------------

  testWidgets('indicator reads "page 1" on the first page', (tester) async {
    await pumpReader(tester, initialPage: 1);
    expect(find.text('page 1'), findsOneWidget);
    expect(find.text('604 / 1'), findsNothing);
  });

  testWidgets('indicator reads "page 2" on the second page', (tester) async {
    await pumpReader(tester, initialPage: 2);
    expect(find.text('page 2'), findsOneWidget);
  });

  testWidgets('no bottom navigation bar is present', (tester) async {
    await pumpReader(tester, initialPage: 1);
    expect(find.byType(BottomAppBar), findsNothing);
    final scaffold = tester.widget<Scaffold>(find.byType(Scaffold));
    expect(scaffold.bottomNavigationBar, isNull);
  });

  testWidgets('no left/right arrow controls remain', (tester) async {
    await pumpReader(tester, initialPage: 10);
    expect(find.byIcon(Icons.chevron_left), findsNothing);
    expect(find.byIcon(Icons.chevron_right), findsNothing);
    expect(find.byIcon(Icons.arrow_forward), findsNothing);
  });

  testWidgets('top bar uses the grey surface', (tester) async {
    await pumpReader(tester, initialPage: 1);
    final appBar = tester.widget<AppBar>(find.byType(AppBar));
    expect(appBar.backgroundColor, MushafColors.light.readerBar);
  });

  // ---- RTL navigation -----------------------------------------------------

  testWidgets('RTL: dragging toward the right advances to the next page', (
    tester,
  ) async {
    await pumpReader(tester, initialPage: 1);
    expect(find.text('page 1'), findsOneWidget);

    await swipeRight(tester);
    expect(find.text('page 2'), findsOneWidget);

    await swipeRight(tester);
    expect(find.text('page 3'), findsOneWidget);
  });

  testWidgets('RTL: dragging toward the left goes back a page', (tester) async {
    await pumpReader(tester, initialPage: 5);
    await swipeLeft(tester);
    expect(find.text('page 4'), findsOneWidget);
    await swipeLeft(tester);
    expect(find.text('page 3'), findsOneWidget);
  });

  testWidgets('page 1 cannot move backward', (tester) async {
    await pumpReader(tester, initialPage: 1);
    await swipeLeft(tester);
    expect(find.text('page 1'), findsOneWidget);
  });

  testWidgets('page 604 cannot move forward', (tester) async {
    await pumpReader(tester, initialPage: 604);
    await swipeRight(tester);
    expect(find.text('page 604'), findsOneWidget);
  });

  testWidgets('tapping the right edge advances, left edge goes back', (
    tester,
  ) async {
    await pumpReader(tester, initialPage: 10);
    final size = tester.view.physicalSize / tester.view.devicePixelRatio;

    await tester.tapAt(Offset(size.width - 20, size.height / 2));
    await tester.pumpAndSettle();
    expect(find.text('page 11'), findsOneWidget);

    await tester.tapAt(Offset(20, size.height / 2));
    await tester.pumpAndSettle();
    expect(find.text('page 10'), findsOneWidget);
  });

  testWidgets('opens on exactly the requested page, and stays there', (
    tester,
  ) async {
    for (final page in [1, 2, 50, 293, 604]) {
      await pumpReader(tester, initialPage: page);
      expect(find.text('page $page'), findsOneWidget);
      await tester.pump(const Duration(seconds: 1));
      await tester.pumpAndSettle();
      expect(
        find.text('page $page'),
        findsOneWidget,
        reason: 'page $page drifted after settling',
      );
    }
  });

  testWidgets('the page sequence itself is not reversed', (tester) async {
    await pumpReader(tester, initialPage: 300);
    await swipeRight(tester);
    expect(find.text('page 301'), findsOneWidget);
    await swipeLeft(tester);
    expect(find.text('page 300'), findsOneWidget);
  });

  // ---- overflow menu ------------------------------------------------------

  testWidgets('menu offers the reader actions only', (tester) async {
    await pumpReader(tester, initialPage: 1);
    await openMenu(tester);

    expect(find.text('Search'), findsOneWidget);
    expect(find.text('Go To Page'), findsOneWidget);
    expect(find.text('Bookmarks'), findsOneWidget);
    expect(find.text('Dark Mode'), findsOneWidget);
    expect(find.text('Controls'), findsNothing);
  });

  testWidgets('menu follows the theme in both modes', (tester) async {
    await pumpReader(tester, initialPage: 1);

    await openMenu(tester);
    final light = menuSurface(tester).color;
    expect(light, AppTheme.light.bottomSheetTheme.modalBackgroundColor);

    // Toggling closes the sheet like every other row; reopen it to see the
    // change reflected.
    await tapMenuRow(tester, 'Dark Mode');
    await openMenu(tester);

    final dark = menuSurface(tester).color;
    expect(dark, AppTheme.dark.bottomSheetTheme.modalBackgroundColor);
    expect(
      dark,
      isNot(light),
      reason: 'menu must actually change between light and dark',
    );
  });

  testWidgets('menu opens against the bottom edge, clear of the top bar', (
    tester,
  ) async {
    await pumpReader(tester, initialPage: 1);
    final bar = tester.getRect(find.byType(AppBar));

    await openMenu(tester);
    final menu = tester.getRect(menuSurfaceFinder());
    final screen = tester.getRect(find.byType(MaterialApp));

    expect(menu.bottom, closeTo(screen.bottom, 1));
    expect(
      menu.top,
      greaterThan(bar.bottom),
      reason: 'the menu must never cover the reader chrome it was opened from',
    );
    // The sheet's mass, not its top edge: on a short viewport Material caps
    // the sheet at 9/16 of the height, which pushes its top edge above the
    // middle while the sheet itself still sits in the lower half.
    expect(
      menu.center.dy,
      greaterThan(screen.center.dy),
      reason: 'the menu belongs under the thumb, not across the page',
    );
  });

  testWidgets('tapping outside closes the menu and nothing else', (
    tester,
  ) async {
    await pumpReader(tester, initialPage: 10);
    await openMenu(tester);
    expect(find.text('Go To Page'), findsOneWidget);

    // On the scrim above the sheet, and clear of both edge zones.
    await tester.tapAt(const Offset(400, 150));
    await tester.pumpAndSettle();

    expect(find.text('Go To Page'), findsNothing, reason: 'menu should close');
    expect(
      find.byType(QuranReaderScreen),
      findsOneWidget,
      reason: 'the reader must stay open',
    );
    expect(
      find.text('page 10'),
      findsOneWidget,
      reason: 'the tap must not reach the page-turn zones',
    );
  });

  testWidgets('menu rows clear the minimum tap target', (tester) async {
    await pumpReader(tester, initialPage: 1);
    await openMenu(tester);

    for (final label in ['Search', 'Go To Page', 'Bookmarks', 'Dark Mode']) {
      await tester.ensureVisible(find.text(label));
      await tester.pumpAndSettle();
      final row = tester.getRect(
        find
            .ancestor(of: find.text(label), matching: find.byType(InkWell))
            .first,
      );
      expect(
        row.height,
        greaterThanOrEqualTo(48),
        reason: '"$label" is under the minimum tap target',
      );
    }
  });

  // ---- inline search ------------------------------------------------------

  testWidgets(
    'Search turns the bar into a focused field, staying on the page',
    (tester) async {
      await pumpReader(tester, initialPage: 5);
      await openMenu(tester);
      await tester.tap(find.text('Search'));
      await tester.pumpAndSettle();

      final field = find.widgetWithText(TextField, 'Search the Quran');
      expect(
        field,
        findsOneWidget,
        reason: 'hint should be "Search the Quran"',
      );

      // Focused, so the soft keyboard opens.
      expect(
        tester.widget<TextField>(find.byType(TextField)).focusNode?.hasFocus,
        isTrue,
      );

      // Still the reader: the Mushaf PageView is never torn down.
      expect(find.byType(PageView), findsOneWidget);
    },
  );

  testWidgets('searching lists matching verses and jumps to the page', (
    tester,
  ) async {
    await pumpReader(tester, initialPage: 1);
    await openMenu(tester);
    await tester.tap(find.text('Search'));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField), 'الرحمن');
    await tester.pump(const Duration(milliseconds: 400)); // debounce
    await tester.pumpAndSettle();

    final tiles = find.byType(ListTile);
    expect(tiles, findsWidgets, reason: 'expected verse matches');

    await tester.tap(tiles.first);
    await tester.pumpAndSettle();

    // Search closed and the reader moved to a real page.
    expect(find.widgetWithText(TextField, 'Search the Quran'), findsNothing);
    expect(find.byType(PageView), findsOneWidget);
  });

  testWidgets('search keeps the Mushaf page visible, covering nothing', (
    tester,
  ) async {
    await pumpReader(tester, initialPage: 5);
    final pageImage = find.byType(QuranPageImage);
    expect(pageImage, findsWidgets);

    await openMenu(tester);
    await tester.tap(find.text('Search'));
    await tester.pumpAndSettle();

    // Only the bar changed: no results panel over the page while empty.
    expect(pageImage, findsWidgets, reason: 'page must stay on screen');
    expect(find.byType(QuranSearchResults), findsNothing);

    // With a query the panel appears but the page is still mounted behind it.
    await tester.enterText(find.byType(TextField), 'الرحمن');
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();
    expect(find.byType(QuranSearchResults), findsOneWidget);
    expect(pageImage, findsWidgets, reason: 'page must remain behind results');
  });

  testWidgets('opening the keyboard does not resize or squash the page', (
    tester,
  ) async {
    // Start with a system navigation bar present, as on a real handset.
    tester.view.padding = const FakeViewPadding(bottom: 48);
    addTearDown(tester.view.resetPadding);
    addTearDown(tester.view.resetViewInsets);

    await pumpReader(tester, initialPage: 5);
    await tester.pumpAndSettle();
    final before = tester.getRect(find.byType(PageView));

    await openMenu(tester);
    await tester.tap(find.text('Search'));
    await tester.pumpAndSettle();

    // Opening the keyboard both claims the bottom inset and collapses the
    // navigation-bar padding to zero — the two effects that used to resize
    // and nudge the page.
    tester.view.viewInsets = const FakeViewPadding(bottom: 700);
    tester.view.padding = const FakeViewPadding(); // bottom collapses to 0
    await tester.pumpAndSettle();

    final after = tester.getRect(find.byType(PageView));
    expect(after, before, reason: 'keyboard must overlay, not move the page');
  });

  testWidgets('typing does not shift the bar icons sideways', (tester) async {
    await pumpReader(tester, initialPage: 5);
    await openMenu(tester);
    await tester.tap(find.text('Search'));
    await tester.pumpAndSettle();

    // AppBar actions are right-aligned, so a newly inserted button grows the
    // row leftward and steals width from the title: the visible jump is the
    // search field narrowing on the first keystroke.
    final fieldBefore = tester.getRect(find.byType(TextField));

    await tester.enterText(find.byType(TextField), 'ا');
    await tester.pumpAndSettle();

    expect(find.byIcon(Icons.clear), findsOneWidget);
    expect(
      tester.getRect(find.byType(TextField)),
      fieldBefore,
      reason: 'search field resized when text was entered',
    );
  });

  testWidgets('search bar keeps the reader actions visible', (tester) async {
    await pumpReader(tester, initialPage: 5);
    await openMenu(tester);
    await tester.tap(find.text('Search'));
    await tester.pumpAndSettle();

    expect(find.byIcon(Icons.bookmark_border), findsOneWidget);
    expect(find.byIcon(Icons.more_vert), findsOneWidget);
  });

  testWidgets('closing search restores the page indicator', (tester) async {
    await pumpReader(tester, initialPage: 7);
    await openMenu(tester);
    await tester.tap(find.text('Search'));
    await tester.pumpAndSettle();
    expect(find.text('page 7'), findsNothing);

    await tester.tap(find.byIcon(Icons.arrow_back));
    await tester.pumpAndSettle();
    expect(find.text('page 7'), findsOneWidget);
  });

  testWidgets('the back arrow exits search without leaving the reader', (
    tester,
  ) async {
    await pumpReader(tester, initialPage: 7);
    await openMenu(tester);
    await tester.tap(find.text('Search'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'الرحمن');
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(Icons.arrow_back));
    await tester.pumpAndSettle();

    expect(
      find.byType(QuranReaderScreen),
      findsOneWidget,
      reason: 'back out of search must not pop the reader',
    );
    expect(find.byType(TextField), findsNothing, reason: 'search should close');
    expect(find.byType(QuranSearchResults), findsNothing);
    expect(find.text('page 7'), findsOneWidget);
  });

  testWidgets('the system back gesture exits search first, then the reader', (
    tester,
  ) async {
    await pumpReader(tester, initialPage: 7);
    await openMenu(tester);
    await tester.tap(find.text('Search'));
    await tester.pumpAndSettle();

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();

    expect(find.byType(QuranReaderScreen), findsOneWidget);
    expect(find.byType(TextField), findsNothing);
    expect(find.text('page 7'), findsOneWidget);
  });

  // ---- go to page ---------------------------------------------------------

  testWidgets('Go to Page modal exposes Page, Verse, Surah and Go', (
    tester,
  ) async {
    await pumpReader(tester, initialPage: 1);
    await openMenu(tester);
    await tester.tap(find.text('Go To Page'));
    await tester.pumpAndSettle();

    expect(find.text('Page'), findsWidgets);
    expect(find.text('Verse'), findsOneWidget);
    expect(find.text('Surah'), findsWidgets);
    expect(find.byType(DropdownButtonFormField<Surah>), findsOneWidget);
    expect(find.widgetWithText(FilledButton, 'Go'), findsOneWidget);
  });

  testWidgets('Go to Page navigates to the entered page', (tester) async {
    await pumpReader(tester, initialPage: 1);
    await openMenu(tester);
    await tester.tap(find.text('Go To Page'));
    await tester.pumpAndSettle();

    await tester.enterText(find.byKey(GoToPageDialog.pageFieldKey), '300');
    await tester.tap(find.widgetWithText(FilledButton, 'Go'));
    await tester.pumpAndSettle();

    expect(find.text('page 300'), findsOneWidget);
  });

  testWidgets('Go to Page rejects an out-of-range page', (tester) async {
    await pumpReader(tester, initialPage: 1);
    await openMenu(tester);
    await tester.tap(find.text('Go To Page'));
    await tester.pumpAndSettle();

    await tester.enterText(find.byKey(GoToPageDialog.pageFieldKey), '999');
    await tester.tap(find.widgetWithText(FilledButton, 'Go'));
    await tester.pumpAndSettle();

    expect(find.textContaining('between 1 and 604'), findsOneWidget);
    // The dialog stays open rather than navigating.
    expect(find.widgetWithText(FilledButton, 'Go'), findsOneWidget);
  });

  // ---- bookmarks ----------------------------------------------------------

  testWidgets('the bookmark action toggles and persists the current page', (
    tester,
  ) async {
    await pumpReader(tester, initialPage: 42);

    await tester.tap(find.byIcon(Icons.bookmark_border));
    await tester.pumpAndSettle();

    expect(find.byIcon(Icons.bookmark), findsOneWidget);
    expect(bookmarks.rows, hasLength(1));

    await tester.tap(find.byIcon(Icons.bookmark));
    await tester.pumpAndSettle();

    expect(find.byIcon(Icons.bookmark_border), findsOneWidget);
    expect(bookmarks.rows, isEmpty);
  });

  testWidgets('toggling the bookmark is silent either way', (tester) async {
    await pumpReader(tester, initialPage: 42);

    await tester.tap(find.byIcon(Icons.bookmark_border));
    await tester.pumpAndSettle();
    expect(find.byType(SnackBar), findsNothing);

    await tester.tap(find.byIcon(Icons.bookmark));
    await tester.pumpAndSettle();
    expect(find.byType(SnackBar), findsNothing);
    expect(bookmarks.rows, isEmpty);
    expect(find.byIcon(Icons.bookmark_border), findsOneWidget);
  });

  testWidgets('a saved bookmark records the page it was saved from', (
    tester,
  ) async {
    await pumpReader(tester, initialPage: 42);

    await tester.tap(find.byIcon(Icons.bookmark_border));
    await tester.pumpAndSettle();

    final saved = bookmarks.rows.single;
    final page = metadataRepository.getPage(42);
    expect(saved.pageNumber, 42);
    // The verse the page opens with, not merely the page number: this is what
    // makes the bookmark a position in the Quran rather than a page index.
    expect(saved.surahId, page.startSurahId);
    expect(saved.ayahNumber, page.startAyahNumber);
    expect(saved.juzNumber, page.juzNumber);
    expect(saved.label, isNotEmpty);
  });

  testWidgets('the bookmark mark follows the page as it is turned', (
    tester,
  ) async {
    await pumpReader(tester, initialPage: 42);

    await tester.tap(find.byIcon(Icons.bookmark_border));
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.bookmark), findsOneWidget);

    // Page 43 is not saved, so the mark must empty out on the turn...
    await swipeRight(tester);
    expect(find.text('page 43'), findsOneWidget);
    expect(find.byIcon(Icons.bookmark_border), findsOneWidget);

    // ...and fill back in on the way back to 42.
    await swipeLeft(tester);
    expect(find.text('page 42'), findsOneWidget);
    expect(find.byIcon(Icons.bookmark), findsOneWidget);
  });

  testWidgets('the bookmark mark survives a rotation', (tester) async {
    await pumpReader(tester, initialPage: 42);

    await tester.tap(find.byIcon(Icons.bookmark_border));
    await tester.pumpAndSettle();

    // 800x600 to 600x800 — the reader's State is kept across the relayout, so
    // both the page and its mark have to come through unchanged.
    tester.view.physicalSize = const Size(1800, 2400);
    addTearDown(tester.view.resetPhysicalSize);
    await tester.pumpAndSettle();

    expect(find.text('page 42'), findsOneWidget);
    expect(find.byIcon(Icons.bookmark), findsOneWidget);
  });

  testWidgets('a bookmark opened from the menu turns this reader to its page', (
    tester,
  ) async {
    await pumpReader(tester, initialPage: 42);

    await tester.tap(find.byIcon(Icons.bookmark_border));
    await tester.pumpAndSettle();

    // Move away, then follow the bookmark back from the menu.
    await swipeRight(tester);
    expect(find.text('page 43'), findsOneWidget);

    await openMenu(tester);
    await tester.tap(find.text('Bookmarks'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Page 42'));
    await tester.pumpAndSettle();

    expect(find.text('page 42'), findsOneWidget);
    // Back on the reader that was already open, not a second copy of it.
    expect(find.byType(QuranReaderScreen), findsOneWidget);
  });

  // ---- dark mode ----------------------------------------------------------

  testWidgets('Dark Mode toggles the theme and persists it', (tester) async {
    await pumpReader(tester, initialPage: 1);
    expect(
      Theme.of(tester.element(find.byType(Scaffold))).brightness,
      Brightness.light,
    );

    await openMenu(tester);
    await tapMenuRow(tester, 'Dark Mode');

    expect(
      Theme.of(tester.element(find.byType(Scaffold))).brightness,
      Brightness.dark,
      reason: 'theme should flip to dark',
    );
    expect(prefs.getString(SettingsRepositoryImpl.themeModeKey), 'dark');
  });
}
