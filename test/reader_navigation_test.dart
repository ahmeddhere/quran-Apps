// Reader behaviour: RTL navigation with the page sequence intact (1 -> 604),
// the "page n" indicator, the flat top bar with no arrow controls, and the
// index menu's Search / Go To Page / Tools / Dark Mode actions.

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
import 'package:quran_app/features/help/presentation/help_screen.dart';
import 'package:quran_app/features/notes/domain/word_note_repository.dart';
import 'package:quran_app/features/quran/data/mushaf_page_store.dart';
import 'package:quran_app/features/quran/data/quran_database_data_source.dart';
import 'package:quran_app/features/quran/data/quran_metadata_repository_impl.dart';
import 'package:quran_app/features/quran/domain/quran_metadata_repository.dart';
import 'package:quran_app/features/quran/domain/surah.dart';
import 'package:quran_app/features/quran/presentation/quran_reader_screen.dart';
import 'package:quran_app/features/quran/presentation/widgets/go_to_page_dialog.dart';
import 'package:quran_app/features/quran/presentation/widgets/quran_search_results.dart';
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
import 'package:quran_app/l10n/l10n.dart';
import 'package:quran_app/l10n/somali_fallback_localizations.dart';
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
      File('assets/quran_app.db').absolute.path,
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
    Locale? locale,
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
                initialAutoScrollSpeed: repository.getAutoScrollSpeed(),
              );
            },
          ),
        ],
        child: Consumer<ThemeProvider>(
          builder: (context, theme, _) => MaterialApp(
            themeMode: theme.themeMode,
            theme: AppTheme.light,
            darkTheme: AppTheme.dark,
            locale: locale,
            supportedLocales: AppLocalizations.supportedLocales,
            localizationsDelegates: const [
              ...AppLocalizations.localizationsDelegates,
              ...somaliFallbackDelegates,
            ],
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
  /// `showReaderIndexSheet`). The reader's Search/Go To Page/Tools/Dark
  /// Mode/Auto Scroll/Translation menu moved behind its "More options"
  /// button; [openMenu] reaches that in one step for tests that only care
  /// about it.
  Future<void> openIndexSheet(WidgetTester tester) async {
    await tester.tap(find.byTooltip('Index and menu'));
    await tester.pumpAndSettle();
  }

  Future<void> openMenu(WidgetTester tester) async {
    await tester.tap(find.byTooltip('More options'));
    await tester.pumpAndSettle();
  }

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
      'Add bookmark',
      // Go To Page and Settings live behind this one button now.
      'More options',
      // Light is the default theme, so this is the switch's label at rest.
      'Switch to dark mode',
    ]) {
      expect(
        find.descendant(of: bar, matching: find.byTooltip(label)),
        findsOneWidget,
        reason: '"$label" missing from the bar',
      );
    }
    // The search pill already carries its label as visible text, so unlike
    // its icon-only neighbours it has no separate long-press Tooltip.
    expect(
      find.descendant(of: bar, matching: find.text('Search the Mushaf')),
      findsOneWidget,
      reason: '"Search the Mushaf" missing from the bar',
    );
    // Menu, bookmark and the theme switch are all ReaderBarButton, equal
    // weight; the search pill and the "More options" overflow are each
    // their own control, not a fourth and fifth one of these.
    expect(
      find.descendant(of: bar, matching: find.byType(ReaderBarButton)),
      findsNWidgets(3),
      reason:
          'a fourth ReaderBarButton means the bar has started growing again',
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
      'More options',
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

  // An Arabic interface lays every screen out right-to-left; the Mushaf's own
  // page order is right-to-left already and must not be mirrored a second
  // time by it.
  testWidgets('Arabic interface: the reader is right-to-left, opens on the '
      'requested page, and dragging toward the right still advances', (
    tester,
  ) async {
    await pumpReader(tester, initialPage: 5, locale: const Locale('ar'));
    expect(find.text('page 5'), findsOneWidget);
    // The reader's bars follow the Arabic interface right-to-left; only the
    // swipe axis stays pinned, so the page order is not flipped twice.
    expect(
      Directionality.of(tester.element(find.byType(Scaffold).first)),
      TextDirection.rtl,
    );
    expect(
      Directionality.of(tester.element(find.byType(PageView))),
      TextDirection.ltr,
    );

    await swipeRight(tester);
    expect(find.text('page 6'), findsOneWidget);

    await swipeLeft(tester);
    await swipeLeft(tester);
    expect(find.text('page 4'), findsOneWidget);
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

  testWidgets('a touch on either edge turns no page', (tester) async {
    await pumpReader(tester, initialPage: 10);
    final size = tester.view.physicalSize / tester.view.devicePixelRatio;

    await tester.tapAt(Offset(size.width - 20, size.height / 2));
    await tester.pumpAndSettle();
    expect(find.text('page 10'), findsOneWidget);

    await tester.tapAt(Offset(20, size.height / 2));
    await tester.pumpAndSettle();
    expect(find.text('page 10'), findsOneWidget);

    // Swiping still turns it.
    await swipeRight(tester);
    expect(find.text('page 11'), findsOneWidget);
  });

  testWidgets('a screen reader still turns the page from either edge', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await pumpReader(tester, initialPage: 10);

    tester.semantics.tap(find.semantics.byLabel('Next page'));
    await tester.pumpAndSettle();
    expect(find.text('page 11'), findsOneWidget);

    tester.semantics.tap(find.semantics.byLabel('Previous page'));
    await tester.pumpAndSettle();
    expect(find.text('page 10'), findsOneWidget);
    semantics.dispose();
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

  testWidgets('menu offers only what has no destination of its own', (
    tester,
  ) async {
    await pumpReader(tester, initialPage: 1);
    await openMenu(tester);

    // Go To Page, Settings and Help: the actions with nowhere else to live
    // once the bar was cut to four buttons.
    expect(find.text('AI Search'), findsNothing);
    expect(find.text('Go To Page'), findsOneWidget);
    expect(find.text('Settings'), findsOneWidget);
    expect(find.text('Help'), findsOneWidget);

    // Everything else already has its own real destination elsewhere —
    // Dark Mode on the bar itself, Auto Scroll/Audio as floating buttons,
    // Translation and Subac under Tools — so none of it is duplicated here.
    expect(find.text('Tools'), findsNothing);
    expect(find.text('Dark Mode'), findsNothing);
    expect(find.text('Auto Scroll'), findsNothing);
    expect(find.text('Translation'), findsNothing);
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

    for (final label in ['Go To Page', 'Settings', 'Help']) {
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

  testWidgets('Help opens the guide, and back returns to the same page', (
    tester,
  ) async {
    await pumpReader(tester, initialPage: 42);
    await openMenu(tester);
    await tester.tap(find.text('Help'));
    await tester.pumpAndSettle();

    expect(find.byType(HelpScreen), findsOneWidget);
    expect(find.text('Reading the Mushaf'), findsOneWidget);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byType(HelpScreen), findsNothing);
    expect(find.text('page 42'), findsOneWidget);
  });

  // ---- index sheet ----------------------------------------------------
  //
  // Surahs, Parts and Bookmarks moved off a standalone bottom navigation bar
  // into one tabbed sheet the hamburger opens — see `showReaderIndexSheet`.
  // The bar itself is gone.

  testWidgets('the hamburger opens the Index sheet, three tabs pinned above '
      'the same reading position', (tester) async {
    final semantics = tester.ensureSemantics();
    await pumpReader(tester, initialPage: 5);
    await openIndexSheet(tester);

    // The header title and the selected tab's pill — both read "Index". The
    // other tabs are bare icons that still announce their names.
    expect(find.text('Index'), findsNWidgets(2));
    for (final tab in ['Parts', 'Bookmarks']) {
      expect(
        find.bySemanticsLabel(tab),
        findsOneWidget,
        reason: '$tab tab missing',
      );
    }
    semantics.dispose();
    expect(find.textContaining('Al-Faatiha'), findsWidgets);
  });

  // The Index follows the interface language — labels and Surah names alike
  // — and lays out right-to-left only for Arabic.
  testWidgets('Arabic interface: the Index sheet reads in Arabic, '
      'right-to-left', (tester) async {
    final semantics = tester.ensureSemantics();
    await pumpReader(tester, initialPage: 5, locale: const Locale('ar'));
    await tester.tap(find.byTooltip('الفهرس والقائمة'));
    await tester.pumpAndSettle();

    expect(find.text('الفهرس'), findsNWidgets(2));
    expect(find.bySemanticsLabel('الأجزاء'), findsOneWidget);
    expect(find.text('الجزء 1'), findsWidgets);
    expect(find.text('الفاتحة'), findsOneWidget);
    expect(find.text('البقرة'), findsOneWidget);
    expect(find.textContaining('Al-Faatiha'), findsNothing);
    expect(
      Directionality.of(tester.element(find.text('الفاتحة'))),
      TextDirection.rtl,
    );

    // The Parts tab names each marker's Surah in Arabic too.
    await tester.tap(find.bySemanticsLabel('الأجزاء'));
    await tester.pumpAndSettle();
    expect(find.textContaining('الفاتحة: 1'), findsOneWidget);
    expect(find.textContaining('Al-Faatiha'), findsNothing);
    semantics.dispose();
  });

  testWidgets('Somali interface: the Index sheet reads in Somali, '
      'left-to-right', (tester) async {
    final semantics = tester.ensureSemantics();
    await pumpReader(tester, initialPage: 5, locale: const Locale('so'));
    await tester.tap(find.byTooltip('Tusmada iyo liiska'));
    await tester.pumpAndSettle();

    expect(find.text('Tusmada'), findsNWidgets(2));
    expect(find.bySemanticsLabel('Qaybaha'), findsOneWidget);
    expect(find.text('Al-Faatiha'), findsOneWidget);
    expect(find.text('الفاتحة'), findsNothing);
    expect(
      Directionality.of(tester.element(find.text('Al-Faatiha'))),
      TextDirection.ltr,
    );
    semantics.dispose();
  });

  testWidgets(
    'the top bar stays up until explicitly hidden — no auto-hide timer',
    (tester) async {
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

      // No countdown left to time it out — waiting well past what used to
      // be the auto-hide delay changes nothing.
      await tester.pump(const Duration(seconds: 10));
      await tester.pumpAndSettle();
      expect(inFrame(), isTrue);

      // An explicit tap in the middle of the page is what hides it now.
      final size = tester.view.physicalSize / tester.view.devicePixelRatio;
      await tester.tapAt(Offset(size.width / 2, size.height / 2));
      await tester.pumpAndSettle();
      expect(inFrame(), isFalse);

      // A swipe/page turn must never touch chrome visibility either way —
      // see `_onPageChanged` — only a direct tap does, which is the one
      // thing this whole test is about.
      await swipeRight(tester);
      expect(inFrame(), isFalse);
    },
  );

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

  testWidgets('the search icon activates a focused inline field in the bar', (
    tester,
  ) async {
    await pumpReader(tester, initialPage: 5);
    await openSearch(tester);

    final field = find.byType(TextField);
    expect(field, findsOneWidget);
    expect(
      tester.widget<TextField>(field).decoration?.hintText,
      'Search verses or a page (1–604)',
    );

    // Focused, so the soft keyboard opens.
    expect(tester.widget<TextField>(field).focusNode?.hasFocus, isTrue);

    // Inline, not a pushed route — the reader stays the one screen, the
    // Mushaf still mounted underneath the field.
    expect(find.byType(QuranReaderScreen), findsOneWidget);
    expect(find.byType(PageView), findsOneWidget);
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
    expect(find.byType(QuranReaderScreen), findsOneWidget);
    expect(find.byType(PageView), findsOneWidget);
  });

  testWidgets('a page number in the search turns to that page', (tester) async {
    await pumpReader(tester, initialPage: 1);
    await openSearch(tester);

    await tester.enterText(find.byType(TextField), '50');
    await tester.pumpAndSettle();

    // One row for the page, no verse search for the digits.
    expect(find.byKey(const Key('quran-page-jump')), findsOneWidget);
    expect(find.byType(QuranSearchResults), findsNothing);
    expect(find.text('Page 50'), findsOneWidget);

    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pumpAndSettle();

    expect(find.byType(TextField), findsNothing, reason: 'search closed');
    expect(tester.widget<PageView>(find.byType(PageView)).controller?.page, 49);
  });

  testWidgets('a page outside 1–604 shows the range and does not move', (
    tester,
  ) async {
    await pumpReader(tester, initialPage: 5);
    await openSearch(tester);

    await tester.enterText(find.byType(TextField), '605');
    await tester.pumpAndSettle();
    expect(find.text('Page must be between 1 and 604'), findsOneWidget);

    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pumpAndSettle();

    // Still searching, still on page 5.
    expect(find.byType(TextField), findsOneWidget);
    expect(tester.widget<PageView>(find.byType(PageView)).controller?.page, 4);
  });

  testWidgets('the results drop down capped, with the Mushaf visible beneath', (
    tester,
  ) async {
    await pumpReader(tester, initialPage: 5);
    await openSearch(tester);

    // Nothing is reported for an empty query: the field has only just
    // been focused.
    expect(find.byType(QuranSearchResults), findsNothing);

    await tester.enterText(find.byType(TextField), 'الرحمن');
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();

    final results = find.byType(QuranSearchResults);
    expect(results, findsOneWidget);

    // Capped at half the screen — the Mushaf underneath stays visible and
    // reachable, unlike the old full-screen results route.
    final screen = tester.getRect(find.byType(MaterialApp));
    expect(tester.getRect(results).bottom, lessThan(screen.bottom));
    expect(find.byType(PageView), findsOneWidget);
  });

  testWidgets(
    'the reader bar returns to its resting state once search closes',
    (tester) async {
      await pumpReader(tester, initialPage: 5);
      final before = tester.getRect(find.byType(ReaderTopBar));

      await openSearch(tester);
      await tester.tap(find.byTooltip('Close search'));
      await tester.pumpAndSettle();

      expect(tester.getRect(find.byType(ReaderTopBar)), before);
      for (final label in ['Index and menu', 'Add bookmark', 'More options']) {
        expect(
          find.descendant(
            of: find.byType(ReaderTopBar),
            matching: find.byTooltip(label),
          ),
          findsOneWidget,
        );
      }
      expect(
        find.descendant(
          of: find.byType(ReaderTopBar),
          matching: find.text('Search the Mushaf'),
        ),
        findsOneWidget,
      );
    },
  );

  testWidgets('closing search leaves the reader where it was', (tester) async {
    await pumpReader(tester, initialPage: 7);
    await openSearch(tester);
    await tester.enterText(find.byType(TextField), 'الرحمن');
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Close search'));
    await tester.pumpAndSettle();

    expect(find.byType(QuranReaderScreen), findsOneWidget);
    expect(find.byType(QuranSearchResults), findsNothing);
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
  // "Go To Page" opens the field-based [GoToPageDialog] directly — there is
  // no intermediate quick-picker sheet to drill through first.

  Future<void> openGoToPageDialog(WidgetTester tester) async {
    await openMenu(tester);
    await tester.tap(find.text('Go To Page'));
    await tester.pumpAndSettle();
  }

  testWidgets('Go To Page opens the field-based dialog directly', (
    tester,
  ) async {
    await pumpReader(tester, initialPage: 1);
    await openGoToPageDialog(tester);

    expect(find.byType(GoToPageDialog), findsOneWidget);
    expect(find.byKey(GoToPageDialog.pageFieldKey), findsOneWidget);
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

    // Portrait to landscape and back — the reader's State is kept across
    // the relayout, so both the page and its mark have to come through
    // unchanged. Landscape's reduced chrome leaves the top bar (and the
    // mark riding it) out of the tree entirely, so the round trip back to
    // portrait is what proves the state survived it, not a mid-rotation
    // check.
    tester.view.physicalSize = const Size(1000, 700);
    addTearDown(tester.view.resetPhysicalSize);
    await tester.pumpAndSettle();
    expect(find.text('page 42'), findsOneWidget);

    tester.view.physicalSize = const Size(700, 1000);
    await tester.pumpAndSettle();

    expect(find.text('page 42'), findsOneWidget);
    expect(find.byIcon(FlutterRemix.bookmark_fill), findsOneWidget);
  });

  testWidgets(
    'a bookmark opened from the Index sheet turns this reader to its page',
    (tester) async {
      await pumpReader(tester, initialPage: 42);

      await tester.tap(find.byIcon(FlutterRemix.bookmark_line));
      await tester.pumpAndSettle();

      // Move away, then follow the bookmark back from its own tab of the
      // Index sheet — Surahs, Parts and Bookmarks all live there now.
      await swipeRight(tester);
      expect(find.text('page 43'), findsOneWidget);

      final semantics = tester.ensureSemantics();
      await openIndexSheet(tester);
      await tester.tap(find.bySemanticsLabel('Bookmarks'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Page 42'));
      await tester.pumpAndSettle();
      semantics.dispose();

      expect(find.text('page 42'), findsOneWidget);
      // Back on the reader that was already open, not a second copy of it.
      expect(find.byType(QuranReaderScreen), findsOneWidget);
    },
  );

  // ---- dark mode ----------------------------------------------------------

  testWidgets('Dark Mode toggles the theme and persists it', (tester) async {
    await pumpReader(tester, initialPage: 1);
    expect(
      Theme.of(tester.element(find.byType(Scaffold))).brightness,
      Brightness.light,
    );

    // The top bar's own sun/moon switch — Dark Mode's one real destination.
    await tester.tap(find.byTooltip('Switch to dark mode'));
    await tester.pumpAndSettle();

    expect(
      Theme.of(tester.element(find.byType(Scaffold))).brightness,
      Brightness.dark,
      reason: 'theme should flip to dark',
    );
    expect(prefs.getString(SettingsRepositoryImpl.themeModeKey), 'dark');
  });
}
