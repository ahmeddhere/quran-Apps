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
import 'package:quran_app/features/audio/data/audio_download_controller.dart';
import 'package:quran_app/features/audio/data/playback_state_repository.dart';
import 'package:quran_app/features/bookmarks/presentation/bookmark_provider.dart';
import 'package:quran_app/features/notes/domain/word_note_repository.dart';
import 'package:quran_app/features/quran/data/mushaf_page_store.dart';
import 'package:quran_app/features/quran/data/quran_database_data_source.dart';
import 'package:quran_app/features/quran/data/quran_metadata_repository_impl.dart';
import 'package:quran_app/features/quran/domain/quran_metadata_repository.dart';
import 'package:quran_app/features/quran/presentation/quran_reader_screen.dart';
import 'package:quran_app/features/quran/presentation/widgets/mushaf_page_surface.dart';
import 'package:quran_app/features/quran/presentation/widgets/quran_page_metadata.dart';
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

  late Database db;
  late QuranMetadataRepositoryImpl repository;

  setUpAll(() async {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    db = await databaseFactory.openDatabase(
      File('assets/quran_app.db').absolute.path,
      options: OpenDatabaseOptions(readOnly: true),
    );
    repository = QuranMetadataRepositoryImpl(QuranDatabaseDataSource(db));
    await repository.load();
  });

  tearDownAll(() async => db.close());

  Future<void> pumpReader(
    WidgetTester tester, {
    required int initialPage,
    Map<String, Object> preferences = const {},
  }) async {
    SharedPreferences.setMockInitialValues(preferences);
    final prefs = await SharedPreferences.getInstance();
    final playback = buildTestAudioPlaybackService(repository);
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
          Provider<QuranMetadataRepository>.value(value: repository),
          ...readerScreenProviders(AppSettings(prefs)),
          Provider<TagRepository>.value(value: FakeTagRepository()),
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
              quranMetadata: repository,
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
          ChangeNotifierProvider(
            create: (_) => BookmarkProvider(FakeBookmarkRepository()),
          ),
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
      within(page, find.text(repository.getSurahForPage(page).transliteration));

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
    // 'Al-Kahf' is hardcoded rather than read back through [repository], the
    // same source the widget itself is fed from: that keeps this a check
    // against a known real-world fact, not just the widget echoing whatever
    // the repository happens to say.
    await pumpReader(tester, initialPage: 293);
    expect(
      find.descendant(of: frame(293), matching: find.text('Al-Kahf')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: frame(293), matching: find.text("Juz' 15")),
      findsOneWidget,
    );
  });

  testWidgets('the "Show page info" preference hides the whole overlay', (
    tester,
  ) async {
    const page = 50;
    await pumpReader(
      tester,
      initialPage: page,
      preferences: {'reading_show_page_info': false},
    );

    expect(surahNameOn(page), findsNothing);
    expect(juzLabelOn(page), findsNothing);
    expect(pageNumberOn(page), findsNothing);
    // The page itself still fills exactly the space it always did — the
    // bands are reserved, only their labels are withheld — so turning the
    // preference off never reflows the Mushaf underneath it.
    expect(find.byType(MushafPageSurface), findsOneWidget);
  });

  testWidgets('the metadata follows the reader onto the next page', (
    tester,
  ) async {
    // Last page of Juz' 1. Read by pairs of Juz' (Juz' 1–2 are one unit):
    // the default unit, a single Juz', ends at this very page and holds the
    // swipe there — see `_SegmentBoundaryPhysics`.
    await pumpReader(
      tester,
      initialPage: 21,
      preferences: {'reading_scrolling_mode': 'labaJuz'},
    );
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

    // Measured against the screen, which is where the gesture bar is: the
    // reader takes the inset off below the whole frame, so the folio has to
    // end above `screen bottom - 48`, not 48 above the frame's own bottom.
    final screenHeight =
        tester.view.physicalSize.height / tester.view.devicePixelRatio;
    final number = rectOf(tester, page, pageNumberOn(page));
    expect(number.bottom, lessThanOrEqualTo(screenHeight - 48));
  });

  testWidgets('the system bottom inset is taken off the page only once', (
    tester,
  ) async {
    // Regression: the reader's body pads its bottom by the system bar inset,
    // and each leaf's QuranPageMetadata also added that same inset to its
    // folio band, so the page lost it twice. On a page that is bound by
    // height - a tablet, a short window - that cost width as well: a Galaxy
    // Tab A9 (800x1340, 48 dp taskbar) drew a 496 px-wide page block on an
    // 800 px screen.
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(601, 1007); // Tab A9 in dp
    tester.view.viewPadding = const FakeViewPadding(bottom: 48);
    tester.view.padding = const FakeViewPadding(bottom: 48);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetViewPadding);
    addTearDown(tester.view.resetPadding);

    const page = 30;
    await pumpReader(tester, initialPage: page);

    final frameRect = frameRectOf(tester, page);
    final window = tester.getRect(within(page, pageWindow));

    // The frame ends where the system bar begins - not 48 above it.
    expect(frameRect.bottom, moreOrLessEquals(1007 - 48, epsilon: 0.5));

    // Inside it, the page window is the frame less one band at each end and
    // nothing else (no second inset in the bottom band).
    final band = (frameRect.height * 0.042).clamp(22.0, 40.0);
    expect(
      window.height,
      moreOrLessEquals(frameRect.height - 2 * band, epsilon: 0.5),
    );
  });
}
