// Rotation, and that a pinch never zooms the page (pinch-to-zoom is off).
//
// The three things a rotation must not disturb are the page, the reader's
// place inside it, and their zoom — and the right-to-left reading direction
// alongside them. Every assertion here is made by measuring the page itself
// rather than by reading state back out of the reader, so a regression that
// keeps the numbers right and paints the wrong thing still fails.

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
import 'package:quran_app/features/quran/presentation/widgets/quran_page_image.dart';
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
import 'package:wakelock_plus/wakelock_plus.dart';
import 'package:wakelock_plus_platform_interface/wakelock_plus_platform_interface.dart';

import 'support/build_test_audio_download_controller.dart';
import 'support/build_test_playback_state_repository.dart';
import 'support/fake_bookmark_repository.dart';
import 'support/fake_tag_repository.dart';
import 'support/fake_translation_repository.dart';
import 'support/fake_word_note_repository.dart';
import 'support/reader_screen_providers.dart';

/// Stands in for the platform's wakelock, which is a method channel with
/// nothing behind it in a widget test. See keep_screen_awake_test.dart for the
/// app-wide holder's own behaviour; here it is only checked that the reader
/// leaves the lock to it.
class _RecordingWakelock extends WakelockPlusPlatformInterface {
  bool held = false;
  final List<bool> requests = <bool>[];

  @override
  Future<void> toggle({required bool enable}) async {
    requests.add(enable);
    held = enable;
  }

  @override
  Future<bool> get enabled async => held;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  /// The two orientations, in logical pixels at a device ratio of 1.
  const Size landscape = Size(800, 600);
  const Size portrait = Size(600, 800);

  /// Long enough for a leaf turn to settle.
  const Duration turnSettle = Duration(milliseconds: 400);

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

  /// Turns the device. A plain relayout of the reader already mounted — the
  /// State survives, which is exactly the situation under test.
  Future<void> rotateTo(WidgetTester tester, Size size) async {
    tester.view.physicalSize = size;
    await tester.pump();
    // A second frame, so anything that needed one to correct itself has had it
    // and cannot hide behind the first.
    await tester.pump();
  }

  Future<void> pumpReader(
    WidgetTester tester, {
    required int initialPage,
    Size size = landscape,
  }) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = size;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    SharedPreferences.setMockInitialValues({});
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
    await tester.pump();
    await tester.pump();
  }

  // ---- measuring the page -------------------------------------------------

  /// One page's frame, so a measurement can never pick up the leaf beside it
  /// that the PageView is keeping alive.
  Finder frame(int page) => find.byWidgetPredicate(
    (widget) => widget is QuranPageMetadata && widget.pageNumber == page,
  );

  /// The box the page is seen through.
  Rect windowOf(WidgetTester tester, int page) => tester.getRect(
    find.descendant(of: frame(page), matching: find.byType(MushafPageSurface)),
  );

  /// The page itself, which in landscape hangs well below its window.
  Rect scanOf(WidgetTester tester, int page) => tester.getRect(
    find.descendant(of: frame(page), matching: find.byType(QuranPageImage)),
  );

  /// How far down the page the window is sitting, 0 → 1, measured from where
  /// the scan is actually painted.
  double progressOn(WidgetTester tester, int page) {
    final window = windowOf(tester, page);
    final scan = scanOf(tester, page);
    final extent = scan.height - window.height;
    if (extent <= 0) return 0;
    return ((window.top - scan.top) / extent).clamp(0.0, 1.0);
  }

  int currentPage(WidgetTester tester) {
    for (var page = Mushaf.firstPage; page <= Mushaf.lastPage; page++) {
      if (find.text('page $page').evaluate().isNotEmpty) return page;
    }
    fail('the reader is not showing a page number');
  }

  /// Spreads two fingers on the page, by [factor] of their starting distance.
  Future<void> pinchOut(
    WidgetTester tester,
    int page, {
    required double factor,
  }) async {
    final centre = windowOf(tester, page).center;
    const reach = Offset(60, 0);
    final first = await tester.startGesture(centre - reach);
    final second = await tester.startGesture(centre + reach);
    await tester.pump();

    // In steps, as a hand would: a single large jump can be taken for a fling
    // rather than a pinch.
    const double steps = 10;
    final step = reach * (factor - 1) / steps;
    for (var i = 0; i < steps.toInt(); i++) {
      await first.moveBy(-step);
      await second.moveBy(step);
      await tester.pump();
    }
    await first.up();
    await second.up();
    await tester.pump();
  }

  // ---- the two orientations ----------------------------------------------

  testWidgets('portrait shows a page whole; landscape fits its width', (
    tester,
  ) async {
    await pumpReader(tester, initialPage: 10, size: portrait);

    // Upright, the page is inside its window with nothing to scroll — the
    // reader sees the whole leaf, exactly as it did before any of this.
    var window = windowOf(tester, 10);
    var scan = scanOf(tester, 10);
    expect(scan.height, lessThanOrEqualTo(window.height + 0.5));
    expect(scan.width, lessThanOrEqualTo(window.width + 0.5));
    expect(progressOn(tester, 10), 0);

    await rotateTo(tester, landscape);

    // Sideways, it is drawn the full width of the window and runs off the
    // bottom of it: legible script, and room for the reader to pan.
    window = windowOf(tester, 10);
    scan = scanOf(tester, 10);
    expect(scan.width, moreOrLessEquals(window.width, epsilon: 0.5));
    expect(scan.height, greaterThan(window.height * 2));
  });

  testWidgets('the shape of the page is the same in both orientations', (
    tester,
  ) async {
    await pumpReader(tester, initialPage: 10, size: portrait);
    final upright = scanOf(tester, 10);
    await rotateTo(tester, landscape);
    final sideways = scanOf(tester, 10);

    // The page is never stretched to fill a window it does not fit, and its
    // shape is a property of the page rather than of the window it is seen
    // through. (Every page reports the natural shape here — see the store
    // this harness provides.)
    for (final scan in [upright, sideways]) {
      expect(
        scan.width / scan.height,
        moreOrLessEquals(Mushaf.naturalPageAspectRatio, epsilon: 0.01),
      );
    }
  });

  // ---- what a rotation must not disturb -----------------------------------

  testWidgets('a rotation keeps the page and the place inside it', (
    tester,
  ) async {
    await pumpReader(tester, initialPage: 293);

    // Part way down the page, by hand.
    await tester.drag(
      find.byType(MushafPageSurface).first,
      const Offset(0, -300),
    );
    await tester.pump();
    await tester.pump(turnSettle);

    final before = progressOn(tester, 293);
    expect(before, greaterThan(0.2), reason: 'the drag has to have moved it');

    // Upright and back again. Upright there is nowhere to be but the whole
    // page, so the place is kept rather than measured — and handed back.
    await rotateTo(tester, portrait);
    expect(currentPage(tester), 293);

    await rotateTo(tester, landscape);
    expect(currentPage(tester), 293);
    expect(progressOn(tester, 293), moreOrLessEquals(before, epsilon: 0.01));
  });

  testWidgets('a pinch does not zoom the page', (tester) async {
    // Pinch-to-zoom is switched off (MushafPageSurface.pinchToZoom): a touch
    // with two fingers leaves the page exactly as it was.
    await pumpReader(tester, initialPage: 10);
    final before = scanOf(tester, 10);
    await pinchOut(tester, 10, factor: 2.5);
    await tester.pump(turnSettle);
    expect(scanOf(tester, 10), before);
  });

  testWidgets('a rotation leaves the reading direction alone', (tester) async {
    await pumpReader(tester, initialPage: 10, size: portrait);
    await rotateTo(tester, landscape);

    // Right-to-left still: dragging toward the right advances the Mushaf.
    await tester.drag(find.byType(PageView), const Offset(600, 0));
    await tester.pumpAndSettle();
    expect(currentPage(tester), 11);

    await tester.drag(find.byType(PageView), const Offset(-600, 0));
    await tester.pumpAndSettle();
    expect(currentPage(tester), 10);
  });

  // ---- upright and sideways, without a session ----------------------------

  testWidgets('upright, a page cannot be dragged out of its window', (
    tester,
  ) async {
    await pumpReader(tester, initialPage: 10, size: portrait);
    final before = scanOf(tester, 10);

    await tester.drag(
      find.byType(MushafPageSurface).first,
      const Offset(0, -300),
    );
    await tester.pump();
    await tester.pump(turnSettle);

    // Nothing to scroll, so nothing scrolls — and the drag is not quietly
    // swallowed either: the page is exactly where it was.
    expect(scanOf(tester, 10), before);
  });

  // ---- staying awake ------------------------------------------------------

  // The screen is held awake app-wide, by one KeepScreenAwake above the
  // navigator. A reader that took or dropped the lock itself would fight it —
  // popping the reader used to release the lock out from under the screen
  // beneath — so the reader must leave it alone in every orientation.
  testWidgets('the reader leaves the app-wide screen wakelock alone', (
    tester,
  ) async {
    final platform = _RecordingWakelock();
    wakelockPlusPlatformInstance = platform;
    addTearDown(
      () =>
          wakelockPlusPlatformInstance = WakelockPlusPlatformInterface.instance,
    );

    await pumpReader(tester, initialPage: 10, size: portrait);
    await tester.pumpAndSettle();
    await rotateTo(tester, landscape);
    await tester.pumpAndSettle();
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();

    expect(platform.requests, isEmpty);
  });
}
