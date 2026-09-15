// Reader behaviour: RTL navigation with the page sequence intact (1 -> 604),
// the "page n" indicator, the flat top bar with no arrow controls, and the
// index menu's Search / Go To Page / Bookmarks / Dark Mode actions.

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_remix/flutter_remix.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:quran_app/core/constants/mushaf.dart';
import 'package:quran_app/core/theme/app_theme.dart';
import 'package:quran_app/core/theme/reader_chrome_tokens.dart';
import 'package:quran_app/features/audio/data/audio_download_controller.dart';
import 'package:quran_app/features/audio/data/playback_state_repository.dart';
import 'package:quran_app/features/bookmarks/presentation/bookmark_provider.dart';
import 'package:quran_app/features/notes/domain/word_note_repository.dart';
import 'package:quran_app/features/quran/data/mushaf_page_store.dart';
import 'package:quran_app/features/quran/data/quran_database_data_source.dart';
import 'package:quran_app/features/quran/data/quran_metadata_repository_impl.dart';
import 'package:quran_app/features/quran/domain/quran_metadata_repository.dart';
import 'package:quran_app/features/quran/domain/surah.dart';
import 'package:quran_app/features/quran/presentation/quran_reader_screen.dart';
import 'package:quran_app/features/quran/presentation/quran_search_screen.dart';
import 'package:quran_app/features/quran/presentation/widgets/go_to_page_dialog.dart';
import 'package:quran_app/features/quran/presentation/widgets/page_picker_sheet.dart';
import 'package:quran_app/features/quran/presentation/widgets/quran_search_results.dart';
import 'package:quran_app/features/quran/presentation/widgets/reader_chrome_controller.dart';
import 'package:quran_app/features/quran/presentation/widgets/reader_top_bar.dart';
import 'package:quran_app/features/reading_progress/data/reading_progress_repository_impl.dart';
import 'package:quran_app/features/reading_progress/presentation/reading_progress_provider.dart';
import 'package:quran_app/features/settings/data/app_settings.dart';
import 'package:quran_app/features/settings/data/reading_preferences_repository_impl.dart';
import 'package:quran_app/features/settings/data/settings_repository_impl.dart';
import 'package:quran_app/features/settings/domain/settings_repository.dart';
import 'package:quran_app/features/settings/presentation/reading_preferences_provider.dart';
import 'package:quran_app/features/settings/presentation/theme_provider.dart';
import 'package:quran_app/features/tags/domain/tag_repository.dart';
import 'package:quran_app/features/translation/presentation/translation_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'support/build_test_audio_download_controller.dart';
import 'support/build_test_playback_state_repository.dart';
import 'support/fake_bookmark_repository.dart';
import 'support/fake_tag_repository.dart';
import 'support/fake_translation_repository.dart';
import 'support/fake_word_note_repository.dart';
import 'support/reader_screen_providers.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  /// Comfortably more than half the 800px test viewport, so the PageView
  /// always settles onto the neighbouring page rather than snapping back.
  const double swipeDistance = 600;

  late Database db;
  late QuranMetadataRepositoryImpl metadataRepository;
  late SharedPreferences prefs;
  late FakeBookmarkRepository bookmarks;
  late FakeTagRepository tags;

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
    // Landscape now hides the app bar and reciter bar until a side-strip tap
    // (see `_landscapeManualBars`); these tests reach the reader's chrome
    // (menu, Go to Page, bookmark action) directly, so pin the window to
    // portrait rather than riding flutter_test's 800x600 (landscape)
    // default. A test that needs landscape rotates there itself.
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(800, 1000);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
    bookmarks = FakeBookmarkRepository();
    tags = FakeTagRepository();
    final playback = buildTestAudioPlaybackService(metadataRepository);
    final playbackState = PlaybackStateRepository(playback);

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<TranslationProvider>(
            create: (_) => TranslationProvider(
              SettingsRepositoryImpl(prefs),
              repository: FakeTranslationRepository(),
            ),
          ),
          Provider<QuranMetadataRepository>.value(value: metadataRepository),
          ...readerScreenProviders(AppSettings(prefs)),
          Provider<TagRepository>.value(value: tags),
          Provider<WordNoteRepository>.value(value: FakeWordNoteRepository()),
          // The reader asks this for the shape of every page it lays out.
          // Rendering one needs an app support directory to cache into, which
          // `flutter test` has no platform channel behind — so the store here
          // renders nothing and every page reports the Mushaf's natural shape.
          ChangeNotifierProvider<MushafPageStore>.value(
            value: MushafPageStore.unavailable(),
          ),
          ChangeNotifierProvider<PlaybackStateRepository>.value(
            value: playbackState,
          ),
          ChangeNotifierProvider<AudioDownloadController>.value(
            value: buildTestAudioDownloadController(
              quranMetadata: metadataRepository,
              playback: playback,
              playbackState: playbackState,
              appSettings: AppSettings(prefs),
            ),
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
            create: (_) {
              final repository = ReadingPreferencesRepositoryImpl(prefs);
              return ReadingPreferencesProvider(
                repository,
                initialPageType: repository.getPageType(),
                initialShowPageInfo: repository.getShowPageInfo(),
                initialDisplayMarkerPopups: repository.getDisplayMarkerPopups(),
                initialHighlightBookmarks: repository.getHighlightBookmarks(),
                initialVolumeKeyNavigation: repository.getVolumeKeyNavigation(),
                initialScrollingMode: repository.getScrollingMode(),
              );
            },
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

  /// Opens the Index sheet — the hamburger's own destination now (see
  /// `showReaderIndexSheet`). The reader's Search/Go To Page/Bookmarks/Dark
  /// Mode/Auto Scroll/Translation menu moved behind its "More options"
  /// button; [openMenu] reaches that in one step for tests that only care
  /// about it.
  Future<void> openIndexSheet(WidgetTester tester) async {
    await tester.tap(find.byTooltip('Index and menu'));
    await tester.pumpAndSettle();
  }

  Future<void> openMenu(WidgetTester tester) async {
    await openIndexSheet(tester);
    await tester.tap(find.byTooltip('More options'));
    await tester.pumpAndSettle();
  }

  /// A labelled row *of the open sheet*.
  ///
  /// Bare text finders no longer do: "Bookmarks" is a menu row and a bottom
  /// nav destination at the same time, and "Search" is a row and the top
  /// bar's own action label. Everything that means "the menu's row" says so.
  Finder menuRow(String label) =>
      find.descendant(of: find.byType(BottomSheet), matching: find.text(label));

  /// Taps a row of the open menu, scrolling the sheet to it first.
  ///
  /// The sheet is capped at a fraction of the screen and scrolls when its rows
  /// do not all fit, which on this viewport the lower ones do not.
  Future<void> tapMenuRow(WidgetTester tester, String label) async {
    await tester.ensureVisible(menuRow(label));
    await tester.pumpAndSettle();
    await tester.tap(menuRow(label));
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
    expect(find.byIcon(FlutterRemix.arrow_right_s_line), findsNothing);
    expect(find.byIcon(Icons.arrow_forward), findsNothing);
  });

  testWidgets('top bar is a floating glass capsule, clear of every edge', (
    tester,
  ) async {
    await pumpReader(tester, initialPage: 1);

    // No AppBar at all: the chrome is drawn by the reader, not by Material.
    expect(find.byType(AppBar), findsNothing);

    final bar = find.byType(ReaderTopBar);
    expect(bar, findsOneWidget);

    // The capsule surface itself, not the band `ReaderTopBar` reserves — the
    // reserved band still spans the full width from `top: 0`, exactly as a
    // flush bar would; it is the glass pane inside it, offset by the
    // Padding, that actually floats.
    final glassFinder = find
        .descendant(of: bar, matching: find.byType(DecoratedBox))
        .evaluate()
        .where(
          (element) =>
              (element.widget as DecoratedBox).decoration is BoxDecoration &&
              ((element.widget as DecoratedBox).decoration as BoxDecoration)
                      .color !=
                  null,
        )
        .map((element) => element.widget)
        .first;
    final glass = find.byWidgetPredicate((w) => identical(w, glassFinder));

    final painted = tester.widget<DecoratedBox>(glass);
    expect(
      (painted.decoration as BoxDecoration).color,
      ReaderChromeColors.light.surface.withValues(
        alpha: ReaderChromeSizes.capsuleOpacity,
      ),
    );

    // Clear of the top, left and right edges — a floating capsule, not a
    // flush-to-the-edge bar.
    final rect = tester.getRect(glass);
    final screen = tester.getRect(find.byType(MaterialApp));
    expect(rect.top, greaterThan(screen.top));
    expect(
      rect.left,
      closeTo(screen.left + ReaderChromeSizes.capsuleMargin, 0.01),
    );
    expect(
      rect.right,
      closeTo(screen.right - ReaderChromeSizes.capsuleMargin, 0.01),
    );
  });

  testWidgets('the bar carries exactly five actions and no more', (
    tester,
  ) async {
    await pumpReader(tester, initialPage: 1);

    final bar = find.byType(ReaderTopBar);
    for (final label in [
      'Index and menu',
      'Search the Mushaf',
      'Add bookmark',
      'Settings',
      // Light is the default theme, so this is the switch's label at rest.
      'Switch to dark mode',
    ]) {
      expect(
        find.descendant(of: bar, matching: find.byTooltip(label)),
        findsOneWidget,
        reason: '"$label" missing from the bar',
      );
    }
    // Menu, bookmark, the theme switch and settings are all ReaderBarButton,
    // equal weight; the search pill is its own control, not a fifth one of
    // these.
    expect(
      find.descendant(of: bar, matching: find.byType(ReaderBarButton)),
      findsNWidgets(4),
      reason: 'a fifth ReaderBarButton means the bar has started growing again',
    );
  });

  testWidgets('every bar action is labelled for a screen reader', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await pumpReader(tester, initialPage: 1);

    for (final label in [
      'Index and menu',
      'Search the Mushaf',
      'Add bookmark',
      'Settings',
      'Switch to dark mode',
    ]) {
      expect(
        find.bySemanticsLabel(label),
        findsOneWidget,
        reason: 'no semantics node labelled "$label"',
      );
    }
    handle.dispose();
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

    expect(menuRow('Search'), findsOneWidget);
    expect(menuRow('Go To Page'), findsOneWidget);
    expect(menuRow('Bookmarks'), findsOneWidget);
    expect(menuRow('Dark Mode'), findsOneWidget);
    expect(menuRow('Controls'), findsNothing);

    // The reading modes the top bar shed when it was cut to four actions.
    expect(menuRow('Auto Scroll'), findsOneWidget);
    expect(menuRow('Translation'), findsOneWidget);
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
    final bar = tester.getRect(find.byType(ReaderTopBar));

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
      await tester.ensureVisible(menuRow(label));
      await tester.pumpAndSettle();
      final row = tester.getRect(
        find.ancestor(of: menuRow(label), matching: find.byType(InkWell)).first,
      );
      expect(
        row.height,
        greaterThanOrEqualTo(48),
        reason: '"$label" is under the minimum tap target',
      );
    }
  });

  // ---- index sheet ----------------------------------------------------
  //
  // Surahs, Parts and Bookmarks moved off a standalone bottom navigation bar
  // into one tabbed sheet the hamburger opens — see `showReaderIndexSheet`.
  // The bar itself is gone.

  testWidgets('the hamburger opens the Index sheet, three tabs pinned above '
      'the same reading position', (tester) async {
    await pumpReader(tester, initialPage: 5);
    await openIndexSheet(tester);

    // The header title and the first tab's own label — both read "Index".
    expect(find.text('Index'), findsNWidgets(2));
    for (final tab in ['Parts', 'Bookmarks']) {
      expect(find.text(tab), findsOneWidget, reason: '$tab tab missing');
    }
    expect(find.textContaining('Al-Faatiha'), findsWidgets);
  });

  testWidgets('the top bar keeps hiding and returning on its own timer', (
    tester,
  ) async {
    await pumpReader(tester, initialPage: 5);
    await tester.pumpAndSettle();

    bool inFrame() =>
        tester
            .widgetList<AnimatedSlide>(
              find.descendant(
                of: find.byType(ReaderTopBar),
                matching: find.byType(AnimatedSlide),
              ),
            )
            .first
            .offset ==
        Offset.zero;

    expect(inFrame(), isTrue);

    await tester.pump(
      ReaderChromeController.autoHideDelay + const Duration(seconds: 1),
    );
    await tester.pumpAndSettle();
    expect(inFrame(), isFalse);

    await swipeRight(tester);
    expect(inFrame(), isTrue);
  });

  // ---- search ------------------------------------------------------------
  //
  // Search used to take over the top bar: the title became a TextField and the
  // results hung over the page in a height-capped panel. It is a pushed route
  // now, so the reader's bar never changes shape and the results get the whole
  // screen. These cover the contract that replaced it — the route opens
  // focused, it pops back with a page, and the reader turns to it in place
  // rather than being replaced.

  Future<void> openSearch(WidgetTester tester) async {
    await tester.tap(find.byIcon(FlutterRemix.search_line));
    await tester.pumpAndSettle();
  }

  testWidgets('the search icon pushes a focused full-screen route', (
    tester,
  ) async {
    await pumpReader(tester, initialPage: 5);
    await openSearch(tester);

    expect(find.byType(QuranSearchScreen), findsOneWidget);

    final field = find.widgetWithText(TextField, 'Search the Quran');
    expect(field, findsOneWidget, reason: 'hint should be "Search the Quran"');

    // Focused, so the soft keyboard opens.
    expect(
      tester.widget<TextField>(find.byType(TextField)).focusNode?.hasFocus,
      isTrue,
    );

    // The reader is pushed over, not torn down — its position survives.
    // skipOffstage: an opaque route takes the one below it off stage, which
    // is exactly the state being asserted: still mounted, just not painted.
    expect(find.byType(QuranReaderScreen, skipOffstage: false), findsOneWidget);
  });

  testWidgets('the menu reaches the same route as the icon', (tester) async {
    await pumpReader(tester, initialPage: 5);
    await openMenu(tester);
    await tapMenuRow(tester, 'Search');

    expect(find.byType(QuranSearchScreen), findsOneWidget);
  });

  testWidgets('searching lists matching verses and jumps to the page', (
    tester,
  ) async {
    await pumpReader(tester, initialPage: 1);
    await openSearch(tester);

    await tester.enterText(find.byType(TextField), 'الرحمن');
    await tester.pump(const Duration(milliseconds: 400)); // debounce
    await tester.pumpAndSettle();

    final tiles = find.byType(ListTile);
    expect(tiles, findsWidgets, reason: 'expected verse matches');

    await tester.tap(tiles.first);
    await tester.pumpAndSettle();

    // The route popped and the reader — the same one — is showing again.
    expect(find.byType(QuranSearchScreen), findsNothing);
    expect(find.byType(QuranReaderScreen), findsOneWidget);
    expect(find.byType(PageView), findsOneWidget);
  });

  testWidgets('the results get the whole screen, not a capped panel', (
    tester,
  ) async {
    await pumpReader(tester, initialPage: 5);
    await openSearch(tester);

    // Nothing is reported for an empty query: the field has only just been
    // focused.
    expect(find.byType(QuranSearchResults), findsNothing);

    await tester.enterText(find.byType(TextField), 'الرحمن');
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();

    final results = find.byType(QuranSearchResults);
    expect(results, findsOneWidget);

    // Down to the bottom of the screen — the old panel stopped at 45% of it.
    final screen = tester.getRect(find.byType(MaterialApp));
    expect(tester.getRect(results).bottom, closeTo(screen.bottom, 1));
  });

  testWidgets('the reader bar is unchanged by search existing', (tester) async {
    await pumpReader(tester, initialPage: 5);
    final before = tester.getRect(find.byType(ReaderTopBar));

    await openSearch(tester);
    await tester.pageBack();
    await tester.pumpAndSettle();

    expect(tester.getRect(find.byType(ReaderTopBar)), before);
    for (final label in [
      'Index and menu',
      'Search the Mushaf',
      'Add bookmark',
      'Settings',
    ]) {
      expect(
        find.descendant(
          of: find.byType(ReaderTopBar),
          matching: find.byTooltip(label),
        ),
        findsOneWidget,
      );
    }
  });

  testWidgets('backing out of search leaves the reader where it was', (
    tester,
  ) async {
    await pumpReader(tester, initialPage: 7);
    await openSearch(tester);
    await tester.enterText(find.byType(TextField), 'الرحمن');
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();

    await tester.pageBack();
    await tester.pumpAndSettle();

    expect(find.byType(QuranReaderScreen), findsOneWidget);
    expect(find.byType(QuranSearchScreen), findsNothing);
    expect(find.byType(TextField), findsNothing);
    expect(find.text('page 7'), findsOneWidget);
  });

  testWidgets('the system back gesture pops search, not the reader', (
    tester,
  ) async {
    await pumpReader(tester, initialPage: 7);
    await openSearch(tester);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();

    expect(find.byType(QuranReaderScreen), findsOneWidget);
    expect(find.byType(QuranSearchScreen), findsNothing);
    expect(find.text('page 7'), findsOneWidget);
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

    // Opening the keyboard both claims the bottom inset and collapses the
    // navigation-bar padding to zero — the two effects that used to resize
    // and nudge the page.
    tester.view.viewInsets = const FakeViewPadding(bottom: 700);
    tester.view.padding = const FakeViewPadding(); // bottom collapses to 0
    await tester.pumpAndSettle();

    final after = tester.getRect(find.byType(PageView));
    expect(after, before, reason: 'keyboard must overlay, not move the page');
  });

  // ---- go to page ---------------------------------------------------------
  //
  // "Go To Page" opens the quick page-picker sheet now (see
  // `PagePickerSheet`) rather than the field-based dialog directly — its own
  // "Go to a page, Surah or verse" row is what reaches that dialog, so every
  // test below drills one step further in than it used to.

  Future<void> openGoToPageDialog(WidgetTester tester) async {
    await openMenu(tester);
    await tester.tap(find.text('Go To Page'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Go to a page, Surah or verse'));
    await tester.pumpAndSettle();
  }

  testWidgets('Go To Page opens the quick page-picker sheet', (tester) async {
    await pumpReader(tester, initialPage: 1);
    await openMenu(tester);
    await tester.tap(find.text('Go To Page'));
    await tester.pumpAndSettle();

    final sheet = find.byType(PagePickerSheet);
    expect(sheet, findsOneWidget);
    // The header: Surah, current ayah, and a way through to the precise
    // dialog — not the field-based form itself. Scoped to the sheet: the
    // reader's own page margin prints the Surah name too, behind it.
    expect(
      find.descendant(of: sheet, matching: find.text('Al-Faatiha')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: sheet, matching: find.textContaining('aya')),
      findsOneWidget,
    );
    expect(find.text('Go to a page, Surah or verse'), findsOneWidget);
    expect(find.byKey(GoToPageDialog.pageFieldKey), findsNothing);
  });

  testWidgets('the page-picker strip jumps to a tapped nearby page', (
    tester,
  ) async {
    await pumpReader(tester, initialPage: 100);
    await openMenu(tester);
    await tester.tap(find.text('Go To Page'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('102'));
    await tester.pumpAndSettle();

    expect(find.byType(PagePickerSheet), findsNothing);
    expect(find.text('page 102'), findsOneWidget);
  });

  testWidgets('dragging the page-picker progress bar scrubs the strip without '
      'navigating', (tester) async {
    await pumpReader(tester, initialPage: 100);
    await openMenu(tester);
    await tester.tap(find.text('Go To Page'));
    await tester.pumpAndSettle();

    final sheet = find.byType(PagePickerSheet);
    final bar = find.byKey(const ValueKey('page-picker-scrubber'));
    // Comfortably past touch slop, and back near the very start of the
    // Mushaf — a drag this size against an 800px-wide bar could not land
    // anywhere near page 100 again by chance.
    await tester.dragFrom(tester.getTopLeft(bar), const Offset(200, 0));
    await tester.pumpAndSettle();

    // Still open — dragging only previews, it never navigates on its own.
    expect(sheet, findsOneWidget);
    expect(
      find.descendant(of: sheet, matching: find.text('100')),
      findsNothing,
      reason: 'the strip recentred',
    );
  });

  testWidgets('Go to Page modal exposes Page, Verse, Surah and Go', (
    tester,
  ) async {
    await pumpReader(tester, initialPage: 1);
    await openGoToPageDialog(tester);

    expect(find.text('Page'), findsWidgets);
    expect(find.text('Verse'), findsOneWidget);
    expect(find.text('Surah'), findsWidgets);
    expect(find.byType(DropdownButtonFormField<Surah>), findsOneWidget);
    expect(find.widgetWithText(FilledButton, 'Go'), findsOneWidget);
  });

  testWidgets('Go to Page navigates to the entered page', (tester) async {
    await pumpReader(tester, initialPage: 1);
    await openGoToPageDialog(tester);

    await tester.enterText(find.byKey(GoToPageDialog.pageFieldKey), '300');
    await tester.tap(find.widgetWithText(FilledButton, 'Go'));
    await tester.pumpAndSettle();

    expect(find.text('page 300'), findsOneWidget);
  });

  testWidgets('Go to Page rejects an out-of-range page', (tester) async {
    await pumpReader(tester, initialPage: 1);
    await openGoToPageDialog(tester);

    await tester.enterText(find.byKey(GoToPageDialog.pageFieldKey), '999');
    await tester.tap(find.widgetWithText(FilledButton, 'Go'));
    await tester.pumpAndSettle();

    expect(find.textContaining('between 1 and 604'), findsOneWidget);
    // The dialog stays open rather than navigating.
    expect(find.widgetWithText(FilledButton, 'Go'), findsOneWidget);
  });

  testWidgets('Go to Page preselects the current Surah', (tester) async {
    await pumpReader(tester, initialPage: 2);
    await openGoToPageDialog(tester);

    expect(find.text('2. Al-Baqara'), findsOneWidget);
  });

  testWidgets('Go to Page defaults to Al-Faatiha on the first page', (
    tester,
  ) async {
    await pumpReader(tester, initialPage: 1);
    await openGoToPageDialog(tester);

    expect(find.text('1. Al-Faatiha'), findsOneWidget);
  });

  testWidgets(
    'Go to Page jumps to a newly picked Surah when the Page field is untouched',
    (tester) async {
      await pumpReader(tester, initialPage: 1);
      await openGoToPageDialog(tester);

      await tester.tap(find.byType(DropdownButtonFormField<Surah>));
      await tester.pumpAndSettle();
      await tester.tap(find.text('2. Al-Baqara').last);
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Go'));
      await tester.pumpAndSettle();

      expect(find.text('page 2'), findsOneWidget);
    },
  );

  testWidgets('Go to Page opens a Surah + Ayah on the verse\'s own page', (
    tester,
  ) async {
    await pumpReader(tester, initialPage: 1);
    await openGoToPageDialog(tester);

    await tester.tap(find.byType(DropdownButtonFormField<Surah>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('2. Al-Baqara').last);
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(GoToPageDialog.verseFieldKey), '255');
    await tester.tap(find.widgetWithText(FilledButton, 'Go'));
    await tester.pumpAndSettle();

    expect(find.text('page 42'), findsOneWidget);
  });

  // ---- bookmarks ----------------------------------------------------------

  testWidgets('the bookmark action toggles and persists the current page', (
    tester,
  ) async {
    await pumpReader(tester, initialPage: 42);

    await tester.tap(find.byIcon(FlutterRemix.bookmark_line));
    await tester.pumpAndSettle();

    expect(find.byIcon(FlutterRemix.bookmark_fill), findsOneWidget);
    expect(bookmarks.rows, hasLength(1));

    await tester.tap(find.byIcon(FlutterRemix.bookmark_fill));
    await tester.pumpAndSettle();

    expect(find.byIcon(FlutterRemix.bookmark_line), findsOneWidget);
    expect(bookmarks.rows, isEmpty);
  });

  testWidgets('toggling the bookmark is silent either way', (tester) async {
    await pumpReader(tester, initialPage: 42);

    await tester.tap(find.byIcon(FlutterRemix.bookmark_line));
    await tester.pumpAndSettle();
    expect(find.byType(SnackBar), findsNothing);

    await tester.tap(find.byIcon(FlutterRemix.bookmark_fill));
    await tester.pumpAndSettle();
    expect(find.byType(SnackBar), findsNothing);
    expect(bookmarks.rows, isEmpty);
    expect(find.byIcon(FlutterRemix.bookmark_line), findsOneWidget);
  });

  testWidgets('a saved bookmark records the page it was saved from', (
    tester,
  ) async {
    await pumpReader(tester, initialPage: 42);

    await tester.tap(find.byIcon(FlutterRemix.bookmark_line));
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

    await tester.tap(find.byIcon(FlutterRemix.bookmark_line));
    await tester.pumpAndSettle();
    expect(find.byIcon(FlutterRemix.bookmark_fill), findsOneWidget);

    // Page 43 is not saved, so the mark must empty out on the turn...
    await swipeRight(tester);
    expect(find.text('page 43'), findsOneWidget);
    expect(find.byIcon(FlutterRemix.bookmark_line), findsOneWidget);

    // ...and fill back in on the way back to 42.
    await swipeLeft(tester);
    expect(find.text('page 42'), findsOneWidget);
    expect(find.byIcon(FlutterRemix.bookmark_fill), findsOneWidget);
  });

  testWidgets('the bookmark mark survives a rotation', (tester) async {
    await pumpReader(tester, initialPage: 42);

    await tester.tap(find.byIcon(FlutterRemix.bookmark_line));
    await tester.pumpAndSettle();

    // Portrait to landscape — the reader's State is kept across the
    // relayout, so both the page and its mark have to come through
    // unchanged. (The mark rides the app bar, which landscape fades out
    // behind the page but keeps mounted, so `find.byIcon` still sees it.)
    tester.view.physicalSize = const Size(1000, 700);
    addTearDown(tester.view.resetPhysicalSize);
    await tester.pumpAndSettle();

    expect(find.text('page 42'), findsOneWidget);
    expect(find.byIcon(FlutterRemix.bookmark_fill), findsOneWidget);
  });

  testWidgets('a bookmark opened from the menu turns this reader to its page', (
    tester,
  ) async {
    await pumpReader(tester, initialPage: 42);

    await tester.tap(find.byIcon(FlutterRemix.bookmark_line));
    await tester.pumpAndSettle();

    // Move away, then follow the bookmark back from the menu.
    await swipeRight(tester);
    expect(find.text('page 43'), findsOneWidget);

    await openMenu(tester);
    await tapMenuRow(tester, 'Bookmarks');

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
