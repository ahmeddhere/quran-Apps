// Auto Scroll: one feature, one button. Tapping it shows a continuous list
// of the whole Mushaf and starts travelling through it at a constant pace;
// tapping it again ends the session and returns to the paginated view at the
// same page. There is no separate "Continuous Scrolling" toggle — showing
// the continuous list and driving it automatically are the same act.
//
// A tap on the middle of the page pauses the travel exactly where it stands,
// without leaving the continuous view, so the reader can scroll by hand; a
// second tap resumes it from there. A double tap on either edge changes the
// pace.
//
// Nothing here uses pumpAndSettle while a session is running: the drive is a
// live animation with, at the default pace, minutes left to run — a settle
// would wait for a Mushaf that never stops moving. Every step pumps an
// explicit slice of time instead.

import 'dart:io';

import 'package:flutter/gestures.dart'
    show PointerDeviceKind, kDoubleTapTimeout;
import 'package:flutter/material.dart';
import 'package:flutter_remix/flutter_remix.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:quran_app/core/constants/mushaf.dart';
import 'package:quran_app/core/theme/app_theme.dart';
import 'package:quran_app/core/widgets/speed_dial.dart';
import 'package:quran_app/features/audio/data/audio_download_controller.dart';
import 'package:quran_app/features/audio/data/audio_playback_service.dart';
import 'package:quran_app/features/audio/data/playback_state_repository.dart';
import 'package:quran_app/features/audio/domain/audio_file_naming.dart';
import 'package:quran_app/features/audio/domain/download_range.dart';
import 'package:quran_app/features/audio/domain/playback_state.dart';
import 'package:quran_app/features/bookmarks/presentation/bookmark_provider.dart';
import 'package:quran_app/features/notes/domain/word_note_repository.dart';
import 'package:quran_app/features/quran/data/mushaf_page_store.dart';
import 'package:quran_app/features/quran/data/quran_database_data_source.dart';
import 'package:quran_app/features/quran/data/quran_metadata_repository_impl.dart';
import 'package:quran_app/features/quran/domain/quran_metadata_repository.dart';
import 'package:quran_app/features/quran/presentation/quran_reader_screen.dart';
import 'package:quran_app/features/quran/presentation/widgets/ayah_highlight_layer.dart';
import 'package:quran_app/features/quran/presentation/widgets/quran_page_image.dart';
import 'package:quran_app/features/quran/presentation/widgets/quran_page_metadata.dart';
import 'package:quran_app/features/quran/presentation/widgets/reader_top_bar.dart';
import 'package:quran_app/features/reading_progress/data/reading_progress_repository_impl.dart';
import 'package:quran_app/features/reading_progress/presentation/reading_progress_provider.dart';
import 'package:quran_app/features/settings/data/app_settings.dart';
import 'package:quran_app/features/settings/data/reading_preferences_repository_impl.dart';
import 'package:quran_app/features/settings/data/settings_repository_impl.dart';
import 'package:quran_app/features/settings/domain/download_amount.dart';
import 'package:quran_app/features/settings/domain/settings_repository.dart';
import 'package:quran_app/features/settings/presentation/reading_preferences_provider.dart';
import 'package:quran_app/features/settings/presentation/theme_provider.dart';
import 'package:quran_app/features/tags/domain/tag_repository.dart';
import 'package:quran_app/features/translation/presentation/translation_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'support/build_test_audio_download_controller.dart';
import 'support/build_test_playback_state_repository.dart';
import 'support/fake_audio_player_engine.dart';
import 'support/fake_bookmark_repository.dart';
import 'support/fake_tag_repository.dart';
import 'support/fake_translation_repository.dart';
import 'support/fake_word_note_repository.dart';
import 'support/reader_screen_providers.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const Size portrait = Size(400, 800);
  const Size landscape = Size(800, 400);

  const Duration turnSettle = Duration(milliseconds: 400);
  const Duration barTransition = Duration(milliseconds: 300);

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

  // A fresh directory per test, not the bare system temp dir: the audio-sync
  // tests below actually write files there.
  late Directory audioDirectory;

  setUp(() {
    audioDirectory = Directory.systemTemp.createTempSync(
      'continuous_auto_scroll_test',
    );
  });

  tearDown(() {
    if (audioDirectory.existsSync()) audioDirectory.deleteSync(recursive: true);
  });

  /// Set by [pumpReader] on every call — what the audio-sync tests below
  /// drive directly, the same way `reader_playback_highlight_test.dart`
  /// does, rather than going through a real download.
  late AudioPlaybackService playback;

  /// Set alongside [playback] on every [pumpReader] call — what the
  /// followPage-independence test below drives directly via [playAyah], the
  /// same single-ayah-toolbar entry point [PlaybackStateRepository] itself
  /// exposes, rather than [playback] directly (which has no notion of
  /// [PlaybackStatus.followPage] at all).
  late PlaybackStateRepository playbackState;

  Future<void> pumpReader(
    WidgetTester tester, {
    required int initialPage,
    Size size = portrait,
  }) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = size;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    playback = buildTestAudioPlaybackService(
      repository,
      audioDirectory: audioDirectory,
    );
    playbackState = PlaybackStateRepository(playback);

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
        child: Consumer<ThemeProvider>(
          builder: (context, theme, _) => MaterialApp(
            themeMode: theme.themeMode,
            theme: AppTheme.light,
            darkTheme: AppTheme.dark,
            home: QuranReaderScreen(
              key: ValueKey('reader-$initialPage'),
              initialPage: initialPage,
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump();
  }

  Future<void> rotateTo(WidgetTester tester, Size size) async {
    tester.view.physicalSize = size;
    await tester.pump();
    await tester.pump();
  }

  /// A tap on the middle of the page: in every orientation it pauses a
  /// running session, or resumes a paused one.
  /// Middle and edge taps share one detector now, so a plain tap only resolves
  /// once Flutter is sure a second one is not following — waited out here
  /// with a beat to spare past the double-tap window itself.
  Future<void> tapMiddle(WidgetTester tester) async {
    final size = tester.view.physicalSize / tester.view.devicePixelRatio;
    await tester.tapAt(size.center(Offset.zero));
    await tester.pump();
    await tester.pump(kDoubleTapTimeout + const Duration(milliseconds: 50));
  }

  /// A single tap inside the left edge strip, which toggles the chrome — the
  /// same wait for the double-tap window as [tapMiddle].
  Future<void> tapEdge(WidgetTester tester) async {
    await tester.tapAt(const Offset(20, 400));
    await tester.pump();
    await tester.pump(kDoubleTapTimeout + const Duration(milliseconds: 50));
  }

  /// Two taps at the same spot inside the double-tap window, close enough
  /// together to register as one double tap rather than two single ones.
  Future<void> doubleTapAt(WidgetTester tester, Offset position) async {
    await tester.tapAt(position);
    await tester.pump(const Duration(milliseconds: 50));
    await tester.tapAt(position);
    await tester.pump();
  }

  /// The left speed zone, inside the invisible edge strip Auto Scroll's view
  /// reserves for it.
  Future<void> doubleTapLeftEdge(WidgetTester tester) =>
      doubleTapAt(tester, const Offset(20, 400));

  /// The right speed zone.
  Future<void> doubleTapRightEdge(WidgetTester tester) =>
      doubleTapAt(tester, const Offset(390, 400));

  int currentPage(WidgetTester tester) {
    for (var page = Mushaf.firstPage; page <= Mushaf.lastPage; page++) {
      if (find.text('page $page').evaluate().isNotEmpty) return page;
    }
    fail('the reader is not showing a page number');
  }

  double offset(WidgetTester tester) => tester
      .state<ScrollableState>(find.byType(Scrollable).first)
      .position
      .pixels;

  double itemExtent(WidgetTester tester) =>
      tester.getSize(find.byType(QuranPageImage).first).height;

  // The chrome slides out of frame now rather than fading in place, so
  // "showing" is an offset of zero rather than an opacity of one. Scoped to
  // the top bar specifically: the reciter bar and the bottom nav move with it
  // and carry transitions of their own, so a bare type finder matches three.
  //
  // Read off where the bar actually *is*, not off the AnimatedSlide's target
  // offset: the target flips to zero the instant the chrome is revealed,
  // while the bar itself is still sliding in from above the screen for the
  // length of the transition. Asking the widget would have a test tap a bar
  // that has not arrived yet.
  //
  // Measured on the menu button *inside* the bar, not on the bar's own type:
  // `ReaderTopBar`'s outermost render object *is* the slide's translation
  // node, and a translation node's own rect is reported before it applies
  // its own offset — only a descendant painted inside it shows the true,
  // travelled position.
  bool barInFrame(WidgetTester tester) =>
      tester
          .getRect(
            find.descendant(
              of: find.byType(ReaderTopBar),
              matching: find.byTooltip('Index and menu'),
            ),
          )
          .top >=
      0;

  /// Brings the top bar back if it has already faded on its own countdown —
  /// a single tap in the edge strip toggles it in Auto Scroll's continuous
  /// view, in every orientation now (see `_immersiveChrome`). Waited out
  /// past the double-tap window so it resolves as the single tap that
  /// toggles the bars, not half of a speed-changing double tap.
  Future<void> revealBarsIfHidden(WidgetTester tester) async {
    // Landscape leaves the top bar out of the tree altogether (see
    // `_immersiveOverlayAppBar`) — there is no bar there to bring back.
    if (find.byType(ReaderTopBar).evaluate().isEmpty) return;
    if (barInFrame(tester)) return;
    await tester.tapAt(const Offset(20, 200));
    await tester.pump();
    // The tap's own gesture-arena wait, then a second, separate pump so the
    // slide-in gets a fresh window to actually run: a single combined pump
    // can spend most of its span waiting out the arena and hand the
    // just-started animation almost no time within the same call, leaving
    // `barInFrame` still reading false — which is exactly what a caller
    // that calls this twice in a row (a redundant reveal, or one nested
    // inside another helper) would then read as "still hidden" and tap
    // again, toggling the chrome straight back off.
    await tester.pump(kDoubleTapTimeout + const Duration(milliseconds: 50));
    await tester.pump(barTransition);
  }

  /// The floating auto-scroll button, whichever of its two states
  /// ([ImmersiveQuickActions]'s tooltip reads "Auto-scroll" when idle and
  /// "Stop auto-scroll" once a session is running) is currently on screen —
  /// so one finder starts a session and ends it.
  Finder autoScrollButtonFinder() => find.byWidgetPredicate(
    (widget) =>
        widget is Tooltip &&
        (widget.message == 'Auto-scroll' ||
            widget.message == 'Stop auto-scroll'),
  );

  /// The reader's one Auto Scroll control — the floating button bottom-right
  /// of the page (see `ImmersiveQuickActions`), which both starts and ends a
  /// session with the same tap.
  Future<void> tapAutoScrollButton(WidgetTester tester) async {
    await revealBarsIfHidden(tester);
    // Let the slide finish before reaching for anything on the bar.
    await tester.pump(barTransition);
    await tester.tap(autoScrollButtonFinder());
    await tester.pump();
    await tester.pump(barTransition);
  }

  /// The current Auto Scroll speed, read straight off the running session's
  /// `SpeedDial` (only present once a session is active) rather than a menu
  /// row — formatted the same way its label already reads ("1.5x").
  Future<String> readSpeed(WidgetTester tester) async {
    final dial = tester.widget<SpeedDial>(find.byType(SpeedDial));
    return '${SpeedDial.formatSpeed(dial.current)}x';
  }

  // ---- the one control ----------------------------------------------------

  testWidgets('the control is present but off in the paginated view', (
    tester,
  ) async {
    await pumpReader(tester, initialPage: 10);
    await revealBarsIfHidden(tester);
    await tester.pump(barTransition);

    // Present, and off: the floating button reads "Auto-scroll", not "Stop
    // auto-scroll", until a session is running — and its speed dial, which
    // only makes sense once one is, is absent entirely.
    expect(find.byTooltip('Auto-scroll'), findsOneWidget);
    expect(find.byTooltip('Stop auto-scroll'), findsNothing);
    expect(find.byType(SpeedDial), findsNothing);

    expect(find.byType(PageView), findsOneWidget);
    expect(find.byType(ListView), findsNothing);
  });

  testWidgets(
    'tapping the button shows the continuous view and starts travelling in '
    'one motion',
    (tester) async {
      await pumpReader(tester, initialPage: 10);
      await tapAutoScrollButton(tester);

      expect(find.byType(PageView), findsNothing);
      expect(find.byType(ListView), findsOneWidget);
      // The page the reader was on is still the one on screen.
      expect(currentPage(tester), 10);

      final started = offset(tester);
      await tester.pump(const Duration(seconds: 3));
      expect(
        offset(tester),
        greaterThan(started),
        reason: 'Auto Scroll should already be travelling',
      );
    },
  );

  testWidgets(
    'tapping the button again ends the session and returns to the paginated '
    'view at the same page',
    (tester) async {
      await pumpReader(tester, initialPage: 10);
      await tapAutoScrollButton(tester);
      await tester.pump(const Duration(seconds: 2));
      final pageDuring = currentPage(tester);

      await tapAutoScrollButton(tester);
      await tester.pump(turnSettle);

      expect(find.byType(PageView), findsOneWidget);
      expect(find.byType(ListView), findsNothing);
      expect(currentPage(tester), pageDuring);
    },
  );

  // ---- pausing and resuming from the middle of the page --------------------

  testWidgets(
    'a tap on the middle pauses the session exactly where it stands and '
    'keeps the continuous view',
    (tester) async {
      await pumpReader(tester, initialPage: 10);
      await tapAutoScrollButton(tester);
      await tester.pump(const Duration(milliseconds: 800));
      await rotateTo(tester, landscape);

      await tapMiddle(tester);
      final held = offset(tester);
      await tester.pump(const Duration(seconds: 2));

      expect(
        offset(tester),
        held,
        reason: 'pausing must not leave it still travelling',
      );
      expect(
        find.byType(ListView),
        findsOneWidget,
        reason: 'pausing must not leave the continuous view',
      );
    },
  );

  testWidgets('tapping the middle again resumes from the paused position', (
    tester,
  ) async {
    await pumpReader(tester, initialPage: 10);
    await tapAutoScrollButton(tester);
    await tester.pump(const Duration(milliseconds: 800));
    await rotateTo(tester, landscape);

    await tapMiddle(tester);
    final held = offset(tester);
    await tester.pump(const Duration(seconds: 2));
    expect(offset(tester), held);

    await tapMiddle(tester);
    await tester.pump(const Duration(seconds: 2));

    expect(
      offset(tester),
      greaterThan(held),
      reason: 'the second tap should pick the pace back up from there',
    );
  });

  testWidgets(
    'in portrait a tap on the middle pauses the session, a tap on a side '
    'strip hides and shows the bars and leaves the session running',
    (tester) async {
      await pumpReader(tester, initialPage: 10);
      await tapAutoScrollButton(tester);
      await tester.pump(const Duration(milliseconds: 800));
      expect(barInFrame(tester), isTrue);

      // Side strip: the bars go, the session keeps travelling.
      await tapEdge(tester);
      await tester.pump(barTransition);
      expect(barInFrame(tester), isFalse, reason: 'the tap hides the bars');

      final before = offset(tester);
      await tester.pump(const Duration(seconds: 1));
      expect(
        offset(tester),
        greaterThan(before),
        reason: 'hiding the bars must not pause the session',
      );

      await tapEdge(tester);
      await tester.pump(barTransition);
      expect(
        barInFrame(tester),
        isTrue,
        reason: 'the next tap brings them back',
      );

      // Middle: the session stops where it stands, the bars stay as they are.
      await tapMiddle(tester);
      final held = offset(tester);
      await tester.pump(const Duration(seconds: 2));
      expect(offset(tester), held, reason: 'the middle tap pauses');
      expect(barInFrame(tester), isTrue, reason: 'pausing leaves the bars');
    },
  );

  testWidgets('the reader can manually scroll the list while it is paused', (
    tester,
  ) async {
    await pumpReader(tester, initialPage: 1);
    await tapAutoScrollButton(tester);
    await tapMiddle(tester);

    final extent = itemExtent(tester);
    await tester.drag(find.byType(ListView), Offset(0, -extent * 3));
    await tester.pump();
    await tester.pump(turnSettle);

    expect(currentPage(tester), greaterThan(1));
  });

  // ---- speed ----------------------------------------------------------------

  testWidgets('a double tap on the right edge speeds the session up', (
    tester,
  ) async {
    await pumpReader(tester, initialPage: 10);
    await tapAutoScrollButton(tester);
    await tester.pump(const Duration(seconds: 1));

    final before = offset(tester);
    await tester.pump(const Duration(seconds: 2));
    final baselineDelta = offset(tester) - before;

    await doubleTapRightEdge(tester);

    final after = offset(tester);
    await tester.pump(const Duration(seconds: 2));
    final fasterDelta = offset(tester) - after;

    expect(
      fasterDelta,
      greaterThan(baselineDelta),
      reason: 'the right edge should speed the travel up',
    );
  });

  testWidgets('a double tap on the left edge slows the session down', (
    tester,
  ) async {
    await pumpReader(tester, initialPage: 10);
    await tapAutoScrollButton(tester);
    // Two taps right, 1x -> 1.5x -> 2x, so there is a faster speed on hand to
    // slow back down from — a double tap left at the default (already the
    // slowest stop) has nowhere to go, which the next test covers.
    await doubleTapRightEdge(tester);
    await doubleTapRightEdge(tester);
    await tester.pump(const Duration(seconds: 1));

    final before = offset(tester);
    await tester.pump(const Duration(seconds: 2));
    final baselineDelta = offset(tester) - before;

    await doubleTapLeftEdge(tester);

    final after = offset(tester);
    await tester.pump(const Duration(seconds: 2));
    final slowerDelta = offset(tester) - after;

    expect(
      slowerDelta,
      lessThan(baselineDelta),
      reason: 'the left edge should slow the travel down',
    );
  });

  testWidgets(
    'a double tap on the left edge does nothing at the slowest stop',
    (tester) async {
      await pumpReader(tester, initialPage: 10);
      await tapAutoScrollButton(tester);
      // 1x -> 0.75x -> 0.5x: down to the slowest stop first.
      await doubleTapLeftEdge(tester);
      await doubleTapLeftEdge(tester);
      await tester.pump(const Duration(seconds: 1));

      final before = offset(tester);
      await tester.pump(const Duration(seconds: 2));
      final baselineDelta = offset(tester) - before;

      // Already at the slowest stop (0.5x) — a further "slow down" must
      // clamp there, not wrap around to the fastest one.
      await doubleTapLeftEdge(tester);

      final after = offset(tester);
      await tester.pump(const Duration(seconds: 2));
      final unchangedDelta = offset(tester) - after;

      expect(
        unchangedDelta,
        moreOrLessEquals(baselineDelta, epsilon: baselineDelta * 0.1),
      );
    },
  );

  testWidgets(
    'speed steps 1x -> 1.25x -> 1.5x -> 2x, clamped at 2x rather than '
    'wrapping back to the slowest stop',
    (tester) async {
      await pumpReader(tester, initialPage: 10);
      await tapAutoScrollButton(tester);
      await tester.pump(const Duration(seconds: 1));

      Future<double> deltaOverTwoSeconds() async {
        final before = offset(tester);
        await tester.pump(const Duration(seconds: 2));
        return offset(tester) - before;
      }

      var previous = await deltaOverTwoSeconds(); // 1x

      // Each tap up is one stop faster: 1.25x, 1.5x, then 2x.
      for (var step = 0; step < 3; step++) {
        await doubleTapRightEdge(tester);
        final faster = await deltaOverTwoSeconds();
        expect(faster, greaterThan(previous));
        previous = faster;
      }

      // A further tap up stays at 2x — there is no stop above it to climb to.
      await doubleTapRightEdge(tester);
      final stillX2 = await deltaOverTwoSeconds();
      expect(stillX2, moreOrLessEquals(previous, epsilon: previous * 0.1));
    },
  );

  testWidgets(
    'speed steps 2x -> 1.5x -> 1.25x -> 1x -> 0.75x -> 0.5x, clamped at 0.5x '
    'rather than wrapping back to 2x',
    (tester) async {
      await pumpReader(tester, initialPage: 10);
      await tapAutoScrollButton(tester);
      // Three taps right, 1x -> 1.25x -> 1.5x -> 2x, so there is a full
      // descent available to step back down through.
      await doubleTapRightEdge(tester);
      await doubleTapRightEdge(tester);
      await doubleTapRightEdge(tester);
      await tester.pump(const Duration(seconds: 1));

      Future<double> deltaOverTwoSeconds() async {
        final before = offset(tester);
        await tester.pump(const Duration(seconds: 2));
        return offset(tester) - before;
      }

      var previous = await deltaOverTwoSeconds(); // 2x

      // Each tap down is one stop slower, all the way to 0.5x.
      for (var step = 0; step < 5; step++) {
        await doubleTapLeftEdge(tester);
        final slower = await deltaOverTwoSeconds();
        expect(slower, lessThan(previous));
        previous = slower;
      }

      // A further tap down stays at 0.5x — there is no stop below it.
      await doubleTapLeftEdge(tester);
      final stillSlowest = await deltaOverTwoSeconds();
      expect(stillSlowest, moreOrLessEquals(previous, epsilon: previous * 0.1));
    },
  );

  testWidgets('the edge double tap paces only the page, never the recitation', (
    tester,
  ) async {
    await pumpReader(tester, initialPage: 10);
    await tapAutoScrollButton(tester);
    final engine = playback.engine as FakeAudioPlayerEngine;

    expect(playback.speed, 1.0);

    // Auto Scroll's pace is independent of the recitation's own speed
    // (see `_AutoScrollSpeed`): slowing the page to keep up must not
    // pitch the voice down, nor racing ahead of it speed the voice up.
    await doubleTapRightEdge(tester);
    await tester.pump(kDoubleTapTimeout + const Duration(milliseconds: 50));
    expect(playback.speed, 1.0);

    await doubleTapLeftEdge(tester);
    await doubleTapLeftEdge(tester);
    await tester.pump(kDoubleTapTimeout + const Duration(milliseconds: 50));
    expect(playback.speed, 1.0);

    expect(engine.speedCalls, isEmpty);
  });

  testWidgets(
    'a double tap on the edge does not pause the session or turn a leaf',
    (tester) async {
      await pumpReader(tester, initialPage: 10);
      await tapAutoScrollButton(tester);
      await tester.pump(const Duration(milliseconds: 500));

      await doubleTapRightEdge(tester);
      await tester.pump(const Duration(seconds: 2));

      // Still travelling — a double tap on the edge must not have been read
      // as the middle tap that pauses.
      final running = offset(tester);
      await tester.pump(const Duration(seconds: 2));
      expect(offset(tester), greaterThan(running));
    },
  );

  // ---- speed selector: works without holding anything -----------------------

  testWidgets(
    'the speed dial is on screen throughout a session, no hold required',
    (tester) async {
      await pumpReader(tester, initialPage: 10);

      // Not offered before a session exists — there is nothing yet for a
      // speed to apply to.
      expect(find.byType(SpeedDial), findsNothing);

      await tapAutoScrollButton(tester);

      // 1x is the session's own default, shown without the reader having
      // touched anything.
      expect(await readSpeed(tester), '1x');

      // Still reachable once the reader pauses — a hold was never part of
      // getting to it.
      await tapMiddle(tester);
      expect(await readSpeed(tester), '1x');
    },
  );

  testWidgets('the speed dial stays in step with wherever a double tap lands', (
    tester,
  ) async {
    await pumpReader(tester, initialPage: 10);
    await tapAutoScrollButton(tester);

    await doubleTapRightEdge(tester);
    await tester.pump();

    expect(
      await readSpeed(tester),
      '1.25x',
      reason: 'the edge double tap and the speed dial share one speed',
    );

    // Lets the double tap's own arrow-hide timer, and the gesture
    // recognizer's internal one, both run out before the test ends —
    // otherwise the framework flags them as still pending at teardown.
    await tester.pump(const Duration(seconds: 1));
  });

  // ---- double-tap direction arrow --------------------------------------------

  testWidgets('a double tap on the right edge flashes a right-facing arrow', (
    tester,
  ) async {
    await pumpReader(tester, initialPage: 10);
    await tapAutoScrollButton(tester);

    expect(find.byIcon(FlutterRemix.skip_forward_line), findsNothing);

    await doubleTapRightEdge(tester);
    await tester.pump();

    expect(find.byIcon(FlutterRemix.skip_forward_line), findsOneWidget);
    expect(find.byIcon(FlutterRemix.skip_back_line), findsNothing);

    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('a double tap on the left edge flashes a left-facing arrow', (
    tester,
  ) async {
    await pumpReader(tester, initialPage: 10);
    await tapAutoScrollButton(tester);
    // Right first so there is a slower stop to descend to — the left arrow
    // is what confirms the tap side, independently of the clamp covered
    // elsewhere.
    await doubleTapRightEdge(tester);
    await tester.pump(const Duration(seconds: 1));

    await doubleTapLeftEdge(tester);
    await tester.pump();

    expect(find.byIcon(FlutterRemix.skip_back_line), findsOneWidget);
    expect(find.byIcon(FlutterRemix.skip_forward_line), findsNothing);

    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('the direction arrow fades back out on its own', (tester) async {
    await pumpReader(tester, initialPage: 10);
    await tapAutoScrollButton(tester);

    await doubleTapRightEdge(tester);
    await tester.pump();
    expect(find.byIcon(FlutterRemix.skip_forward_line), findsOneWidget);

    // Well past the arrow's own hold-and-fade schedule.
    await tester.pump(const Duration(seconds: 1));

    expect(find.byIcon(FlutterRemix.skip_forward_line), findsNothing);
  });

  testWidgets('a plain tap in the middle never shows a direction arrow', (
    tester,
  ) async {
    await pumpReader(tester, initialPage: 10);
    await tapAutoScrollButton(tester);

    await tapMiddle(tester);

    expect(find.byIcon(FlutterRemix.skip_back_line), findsNothing);
    expect(find.byIcon(FlutterRemix.skip_forward_line), findsNothing);
  });

  // ---- continuous, boundary-free travel ---------------------------------------

  testWidgets(
    'auto-scroll drives the list smoothly through a page boundary, never stopping',
    (tester) async {
      await pumpReader(tester, initialPage: 1);
      await tapAutoScrollButton(tester);
      // Fastest stop, so the boundary is reached well inside the sample
      // window below rather than needing one sized for the slow default.
      await doubleTapRightEdge(tester);
      await doubleTapRightEdge(tester);

      // Sampled every two seconds: the position has to keep climbing every
      // time, including across the moment it crosses from page 1 into page
      // 2 — a pause there would be the old page-dwell behaviour leaking
      // back in.
      var last = offset(tester);
      var sawPageChange = false;
      for (var i = 0; i < 32; i++) {
        await tester.pump(const Duration(seconds: 2));
        final now = offset(tester);
        expect(
          now,
          greaterThan(last),
          reason: 'the list stopped moving at sample $i',
        );
        if (currentPage(tester) > 1) sawPageChange = true;
        last = now;
      }
      expect(
        sawPageChange,
        isTrue,
        reason: 'the sample window should have crossed into page 2',
      );
    },
  );

  testWidgets(
    'the end of the Mushaf pauses the session and says so, without leaving '
    'the view',
    (tester) async {
      // Portrait, not landscape: the viewport is then close in height to one
      // item's own extent, so opening on the very last page leaves only a
      // sliver of travel left rather than most of a page's worth of it.
      await pumpReader(tester, initialPage: Mushaf.lastPage);
      await tapAutoScrollButton(tester);
      // Fastest stop, so the sliver is crossed well inside the pump below.
      await doubleTapRightEdge(tester);
      await doubleTapRightEdge(tester);

      await tester.pump(const Duration(seconds: 10));
      await tester.pump(turnSettle);

      expect(
        find.text('Auto-scroll stopped — end of the Mushaf'),
        findsOneWidget,
      );
      // Paused, not ended: the view stays put, ready for the reader to tap
      // the button and return to the paginated view.
      expect(find.byType(ListView), findsOneWidget);

      // Paused (not actively ticking) and with nothing else holding it open,
      // the bar has faded on the ordinary countdown by now — bring it back
      // before reaching for it, the same as anywhere else in the reader.
      await revealBarsIfHidden(tester);
      await tapAutoScrollButton(tester);
      await tester.pump(turnSettle);
      expect(find.byType(PageView), findsOneWidget);
    },
  );

  // ---- the reader's own hand ---------------------------------------------

  testWidgets('a manual drag holds the session and it resumes on release', (
    tester,
  ) async {
    await pumpReader(tester, initialPage: 10);
    await tapAutoScrollButton(tester);
    await tester.pump(const Duration(seconds: 3));

    final gesture = await tester.startGesture(const Offset(200, 400));
    await gesture.moveBy(const Offset(0, -100));
    await tester.pump();

    final held = offset(tester);
    await tester.pump(const Duration(seconds: 3));
    expect(
      offset(tester),
      held,
      reason: 'the session must not fight the reader for the list',
    );

    await gesture.up();
    await tester.pump();
    await tester.pump(turnSettle);
    await tester.pump(const Duration(seconds: 3));
    expect(
      offset(tester),
      greaterThan(held),
      reason: 'the session should carry on once the reader lets go',
    );
  });

  // ---- rotation -----------------------------------------------------------

  testWidgets(
    'a rotation preserves the page and Auto Scroll continues from there',
    (tester) async {
      await pumpReader(tester, initialPage: 50);
      await tapAutoScrollButton(tester);

      await tester.pump(const Duration(seconds: 4));
      final pageBefore = currentPage(tester);

      await rotateTo(tester, landscape);
      expect(
        currentPage(tester),
        pageBefore,
        reason: 'a rotation must not lose the page',
      );

      // Still running, and still climbing, under the new shape.
      final afterRotation = offset(tester);
      await tester.pump(const Duration(seconds: 4));
      expect(
        offset(tester),
        greaterThan(afterRotation),
        reason: 'Auto Scroll must carry on after the rotation',
      );

      await rotateTo(tester, portrait);
      final afterSecondRotation = offset(tester);
      await tester.pump(const Duration(seconds: 4));
      expect(offset(tester), greaterThan(afterSecondRotation));
    },
  );

  testWidgets(
    'a page fills the window\'s width in landscape, the same as it does '
    'turning leaves',
    (tester) async {
      await pumpReader(tester, initialPage: 50, size: landscape);
      await tapAutoScrollButton(tester);
      await tapMiddle(tester);

      final imageWidth = tester
          .getSize(find.byType(QuranPageImage).first)
          .width;

      // Not shrunk to fit both the page's own margin and the shorter
      // landscape body at once — the margin grows instead, the same
      // trade-off the paginated view's own "landscape fits the width" makes,
      // just answered by a taller item rather than a page the reader has to
      // pan to see the rest of.
      expect(imageWidth, moreOrLessEquals(landscape.width, epsilon: 1));
    },
  );

  // ---- page order and RTL are undisturbed --------------------------------

  testWidgets('the pace of travel does not reorder the Mushaf', (tester) async {
    await pumpReader(tester, initialPage: 1);
    await tapAutoScrollButton(tester);

    var last = 1;
    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(seconds: 3));
      final page = currentPage(tester);
      expect(
        page,
        greaterThanOrEqualTo(last),
        reason: 'the page number must never go backwards on its own',
      );
      last = page;
    }
  });

  // ---- spacing between pages ----------------------------------------------

  testWidgets(
    'leaves a tight blank gap between one page\'s margin and the next, for a '
    'smoother continuous transition',
    (tester) async {
      const size = Size(300, 2400);
      await pumpReader(tester, initialPage: 1, size: size);
      await tapAutoScrollButton(tester);

      final imageHeight = itemExtent(tester);
      final blankGap = imageHeight / Mushaf.linesPerPage * 0.5;

      Rect rectFor(int pageNumber) => tester.getRect(
        find.byWidgetPredicate(
          (widget) =>
              widget is QuranPageImage && widget.pageNumber == pageNumber,
        ),
      );

      // Each item is only as tall as its page plus the margin's two bands —
      // not the window, which left a window's worth of slack above and below
      // every page — so two pages sit on screen together here.
      final gap = rectFor(2).top - rectFor(1).bottom;

      // The first scan's folio band, then the blank gap, then the second
      // scan's header band: nothing else between them.
      final bands = QuranPageMetadata.totalHeightFor(imageHeight) - imageHeight;
      expect(
        gap,
        moreOrLessEquals(bands + blankGap, epsilon: imageHeight * 0.02),
      );

      // The whole space between two scans stays a small fraction of a page,
      // so consecutive pages read as one continuous flow rather than a pause
      // between separate sheets.
      expect(gap, lessThan(imageHeight * 0.2));
    },
  );

  // ---- what Auto Scroll preserves ------------------------------------------

  testWidgets('the bookmark action still works while a session is running', (
    tester,
  ) async {
    await pumpReader(tester, initialPage: 10);
    await tapAutoScrollButton(tester);
    // Well under the 3-second immersive-bar hide delay, so the bookmark
    // action is still on screen to tap.
    await tester.pump(const Duration(milliseconds: 500));

    expect(find.byIcon(FlutterRemix.bookmark_line), findsOneWidget);
    await tester.tap(find.byIcon(FlutterRemix.bookmark_line));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));

    expect(find.byIcon(FlutterRemix.bookmark_fill), findsOneWidget);
  });

  testWidgets('dark mode still inverts the pages during a session', (
    tester,
  ) async {
    await pumpReader(tester, initialPage: 10);

    // The top bar's own sun/moon switch — Dark Mode's one real destination.
    await revealBarsIfHidden(tester);
    await tester.pump(barTransition);
    await tester.tap(find.byTooltip('Switch to dark mode'));
    await tester.pump();
    await tester.pump(barTransition);

    await tapAutoScrollButton(tester);
    await tester.pump(const Duration(seconds: 2));

    expect(
      Theme.of(tester.element(find.byType(Scaffold))).brightness,
      Brightness.dark,
      reason: 'a running session must not disturb the theme',
    );
  });

  testWidgets(
    'the mushaf can be scrolled by mouse wheel while a session is paused',
    (tester) async {
      await pumpReader(tester, initialPage: 10);
      await tapAutoScrollButton(tester);
      await rotateTo(tester, landscape);
      await tapMiddle(tester);

      final before = offset(tester);
      final pointer = TestPointer(1, PointerDeviceKind.mouse);
      final center = tester.getCenter(find.byType(ListView));
      tester.binding.handlePointerEvent(pointer.hover(center));
      tester.binding.handlePointerEvent(pointer.scroll(const Offset(0, 300)));
      await tester.pump();

      expect(offset(tester), greaterThan(before));
    },
  );

  // ---- position indicators -------------------------------------------------

  testWidgets(
    "Auto Scroll's view carries Surah, Juz and page in the very same layout "
    'normal reading does',
    (tester) async {
      await pumpReader(tester, initialPage: 10);
      await tapAutoScrollButton(tester);

      // The current page's own margin carries "Juz'" — the same
      // [QuranPageMetadata] normal reading wraps every leaf in, with nothing
      // of Auto Scroll's own added to it. Not necessarily the only one on
      // screen: the list now runs the full height of the window with no
      // fixed bar eating into it, so a neighbouring page's margin can be in
      // view too. The bar's own Surah/page title is unaffected either way.
      expect(find.textContaining("Juz'"), findsWidgets);
      expect(find.text('page 10'), findsOneWidget);
    },
  );

  testWidgets(
    'the paginated bar stays exactly as it was — Juz comes from the margin, '
    'not the bar, in either view',
    (tester) async {
      await pumpReader(tester, initialPage: 10);

      // One "Juz'" on screen — the per-page margin's — and the bar's own
      // page-number text untouched by Auto Scroll's own indicator.
      expect(find.textContaining("Juz'"), findsOneWidget);
      expect(find.text('page 10'), findsOneWidget);
    },
  );

  testWidgets(
    'a running session keeps the indicators open instead of letting the '
    'immersive bar fade',
    (tester) async {
      await pumpReader(tester, initialPage: 10);
      await tapAutoScrollButton(tester);

      // Well past the immersive bar's usual 3-second hide delay: the reader
      // has no way to tap the bar back while a hands-off session is what is
      // carrying them through the Mushaf, so it has to stay up on its own.
      await tester.pump(const Duration(seconds: 5));

      expect(barInFrame(tester), isTrue);
      // At least the current page's own margin — the page now runs the full
      // height of the window with no fixed bar eating into it, so a
      // neighbouring page's margin can be in view too; this only checks that
      // the indicator itself is still there, not how many of them are.
      expect(find.textContaining("Juz'"), findsWidgets);
    },
  );

  testWidgets(
    'a paused session keeps the bar up until the reader puts it away',
    (tester) async {
      await pumpReader(tester, initialPage: 10);
      await tapAutoScrollButton(tester);
      // The middle tap pauses in landscape; back to portrait, where the bar
      // lives — a rotation leaves the session paused.
      await rotateTo(tester, landscape);
      await tapMiddle(tester);
      await rotateTo(tester, portrait);
      final held = offset(tester);

      // Well past the old 3-second countdown: there is deliberately no
      // auto-hide any more (see `ReaderChromeController`), paused or not.
      await tester.pump(const Duration(seconds: 4));
      await tester.pump(barTransition);

      expect(offset(tester), held, reason: 'the session is paused');
      expect(
        barInFrame(tester),
        isTrue,
        reason: 'the bars stay until the reader puts them away',
      );
    },
  );

  // ---- audio sync, same as the paginated view -----------------------------

  testWidgets(
    'a paused session still keeps the bar open while audio is actually playing',
    (tester) async {
      await pumpReader(tester, initialPage: 10);
      await tapAutoScrollButton(tester);
      await rotateTo(tester, landscape);
      await tapMiddle(tester); // pauses the ticker, not the bar's own timer
      // Back to portrait, where the bar lives; a rotation leaves the session
      // paused.
      await rotateTo(tester, portrait);

      // Surah 1 Ayah 1 is its own Bismillah recording, so this needs no
      // separate Bismillah file and starts sounding at once.
      File(
        '${audioDirectory.path}/${AudioFileNaming.fileNameFor(1, 1, 'mp3')}',
      ).writeAsBytesSync([1]);
      await playback.play();
      await tester.pump();

      // Well past the immersive bar's usual 3-second hide delay: a paused
      // ticker alone would let it fade (see the test above), but audio still
      // playing must keep it open regardless — the same as the ordinary
      // reciter bar does outside Auto Scroll.
      await tester.pump(const Duration(seconds: 4));

      expect(barInFrame(tester), isTrue);
    },
  );

  testWidgets(
    'follows the currently playing ayah to a different page, the same as the paginated view does',
    (tester) async {
      final page1 = repository.pageForAyah(1, 1);
      final surah2Page = repository.pageForAyah(2, 1);
      expect(
        surah2Page,
        isNot(page1),
        reason: 'Surah 2 must open on a different page from Surah 1',
      );

      await pumpReader(tester, initialPage: page1);
      await tapAutoScrollButton(tester);
      await tapMiddle(tester); // paused, so only the jump below moves it
      expect(currentPage(tester), page1);

      File(
        '${audioDirectory.path}/${AudioFileNaming.fileNameFor(2, 1, 'mp3')}',
      ).writeAsBytesSync([1]);
      File('${audioDirectory.path}/bismillah.mp3').writeAsBytesSync([1]);

      playback.queue.playAt(2, 1);
      await playback.play(); // Bismillah first — Surah 2 Ayah 1 needs one.
      await tester.pump();
      (playback.engine as FakeAudioPlayerEngine)
          .fireCompleted(); // Bismillah finishes -> Surah 2 Ayah 1 loads.
      await tester.pump();
      await tester.pump();
      // The follow is a smooth glide now, not an instant jump — see
      // _followPlaybackInAutoScroll — so the page only actually reads the
      // new value once it has finished.
      await tester.pumpAndSettle();

      expect(currentPage(tester), surah2Page);
    },
  );

  testWidgets(
    'while playing, the list re-aims onto the recited ayah on each ayah '
    'change and holds still between them — it never creeps ahead on a '
    'guessed pace, and the constant-pace ticker never resumes on its own',
    (tester) async {
      final page1 = repository.pageForAyah(1, 1);
      final surah2Page = repository.pageForAyah(2, 1);
      expect(surah2Page, isNot(page1));
      final surah1AyahCount = repository
          .getSurahs()
          .firstWhere((s) => s.number == 1)
          .ayahCount;

      await pumpReader(tester, initialPage: page1);
      await tapAutoScrollButton(tester);

      for (var ayah = 1; ayah <= surah1AyahCount; ayah++) {
        File(
          '${audioDirectory.path}/${AudioFileNaming.fileNameFor(1, ayah, 'mp3')}',
        ).writeAsBytesSync([1]);
      }
      File(
        '${audioDirectory.path}/${AudioFileNaming.fileNameFor(2, 1, 'mp3')}',
      ).writeAsBytesSync([1]);
      File('${audioDirectory.path}/bismillah.mp3').writeAsBytesSync([1]);

      final engine = playback.engine as FakeAudioPlayerEngine;

      await playback.play(); // Surah 1 Ayah 1 — page 1
      await tester.pump();
      // Auto Scroll's own constant-pace ticker has been free to run during
      // the round trip through the index menu that started this session, so
      // the list can have drifted a little from zero before playback ever
      // locked in. That drift is real, but it is not what this test is
      // about — let the very first ayah's own follow glide settle onto its
      // target before taking the baseline everything else is measured
      // against, the same as every later ayah's own glide is given time to.
      await tester.pump(const Duration(milliseconds: 600));
      final atStart = offset(tester);

      // Through the rest of Al-Fatiha: every ayah is still on page 1, and
      // with no page geometry behind the test's page store the list simply
      // holds where the recited ayah is — it does not race ahead of the
      // reciter on a constant-pace guess the way the old creep did.
      for (var ayah = 2; ayah <= surah1AyahCount; ayah++) {
        engine.fireCompleted();
        await tester.pump();
        await tester.pump(const Duration(seconds: 3));
      }
      expect(offset(tester), moreOrLessEquals(atStart, epsilon: 0.5));

      // Crossing into Surah 2 — a different page — the list glides there to
      // keep the newly recited ayah in view.
      engine.fireCompleted(); // Al-Fatiha done -> Bismillah for Surah 2
      await tester.pump();
      engine.fireCompleted(); // Bismillah done -> Surah 2 Ayah 1
      await tester.pumpAndSettle();
      expect(currentPage(tester), surah2Page);
      final afterCross = offset(tester);
      expect(afterCross, greaterThan(atStart));

      // Nothing further completes: the constant-pace ticker must not pick
      // back up on its own guess.
      await tester.pump(const Duration(seconds: 5));
      expect(offset(tester), moreOrLessEquals(afterCross, epsilon: 0.5));
    },
  );

  testWidgets(
    'still follows the recited ayah when playback started from the ayah '
    'toolbar, which leaves followPage false',
    (tester) async {
      final page1 = repository.pageForAyah(1, 1);
      final surah2Page = repository.pageForAyah(2, 1);
      expect(surah2Page, isNot(page1));

      await pumpReader(tester, initialPage: page1);
      await tapAutoScrollButton(tester);
      await tapMiddle(tester); // pause the ticker, so only the follow moves it

      File(
        '${audioDirectory.path}/${AudioFileNaming.fileNameFor(2, 1, 'mp3')}',
      ).writeAsBytesSync([1]);
      File('${audioDirectory.path}/bismillah.mp3').writeAsBytesSync([1]);

      // The single-ayah toolbar's own entry point, not the reciter bar's
      // continuous one — this is what leaves `PlaybackStatus.followPage`
      // false. Auto Scroll follows regardless: it never gates on that flag.
      await playbackState.playAyah(2, 1);
      expect(playbackState.value.followPage, isFalse);
      await tester.pump();
      (playback.engine as FakeAudioPlayerEngine)
          .fireCompleted(); // Bismillah -> Surah 2 Ayah 1
      await tester.pumpAndSettle();

      expect(currentPage(tester), surah2Page);
    },
  );

  testWidgets('the ticker picks its own pace back up once playback pauses', (
    tester,
  ) async {
    await pumpReader(tester, initialPage: repository.pageForAyah(1, 1));
    await tapAutoScrollButton(tester);

    File(
      '${audioDirectory.path}/${AudioFileNaming.fileNameFor(1, 1, 'mp3')}',
    ).writeAsBytesSync([1]);
    await playback.play();
    await tester.pump();
    await tester.pump(const Duration(seconds: 2));
    final whilePlaying = offset(tester);

    await playback.pause();
    await tester.pump();
    await tester.pump(const Duration(seconds: 2));

    expect(offset(tester), greaterThan(whilePlaying));
  });

  testWidgets(
    'the list is pulled back onto the recited ayah whenever it drifts off — '
    'a nudge, a rotation — not only when the ayah changes',
    (tester) async {
      // The re-aim runs on every playback tick, not just ayah changes: this
      // is what keeps landscape/Auto-Scroll following the highlighted ayah
      // after a rotation reshapes the page it sits on.
      await pumpReader(tester, initialPage: repository.pageForAyah(1, 1));
      await tapAutoScrollButton(tester);
      await tapMiddle(tester); // pause the constant-pace ticker

      File(
        '${audioDirectory.path}/${AudioFileNaming.fileNameFor(1, 1, 'mp3')}',
      ).writeAsBytesSync([1]);
      await playback.play(); // Surah 1 Ayah 1
      await tester.pump();
      await tester.pumpAndSettle();
      final parked = offset(tester);

      // Something moves the list off that verse (here a bare programmatic
      // jump — a rotation's relayout does the same thing to pixels).
      final list = tester.widget<ListView>(find.byType(ListView));
      final ext = list.itemExtent!;
      tester
          .state<ScrollableState>(find.byType(Scrollable).first)
          .position
          .jumpTo(parked + ext * 0.4);
      await tester.pump();
      expect(offset(tester), greaterThan(parked + 1));

      // A plain position tick — the ayah has not changed — pulls it back.
      (playback.engine as FakeAudioPlayerEngine).firePosition(
        const Duration(seconds: 1),
      );
      await tester.pumpAndSettle();
      expect(offset(tester), moreOrLessEquals(parked, epsilon: ext * 0.02));
    },
  );

  testWidgets(
    'a hand drag while the recitation is sounding is left where the reader '
    'put it — the follow does not snap it back',
    (tester) async {
      await pumpReader(tester, initialPage: repository.pageForAyah(1, 1));
      await tapAutoScrollButton(tester);

      File(
        '${audioDirectory.path}/${AudioFileNaming.fileNameFor(1, 1, 'mp3')}',
      ).writeAsBytesSync([1]);
      await playback.play(); // Surah 1 Ayah 1 — page 1
      await tester.pump();
      await tester.pumpAndSettle();

      final ext = tester.widget<ListView>(find.byType(ListView)).itemExtent!;

      // The reader drags the list well forward to read on ahead of the
      // reciter, and lets go.
      await tester.drag(find.byType(ListView), Offset(0, -ext * 1.5));
      await tester.pump();
      await tester.pump(turnSettle);
      final movedTo = offset(tester);
      expect(movedTo, greaterThan(ext));

      // Plain position ticks on the same ayah — the old behaviour would glide
      // the list straight back onto Ayah 1 at the top of page 1.
      for (var i = 0; i < 3; i++) {
        (playback.engine as FakeAudioPlayerEngine).firePosition(
          Duration(seconds: i + 1),
        );
        await tester.pumpAndSettle();
      }
      expect(
        offset(tester),
        moreOrLessEquals(movedTo, epsilon: ext * 0.05),
        reason: 'the recitation follow must not fight the reader for the list',
      );
    },
  );

  testWidgets(
    'a pause/resume tap after a hand drag re-syncs the follow onto the '
    'recited ayah',
    (tester) async {
      await pumpReader(tester, initialPage: repository.pageForAyah(1, 1));
      await tapAutoScrollButton(tester);
      await rotateTo(tester, landscape);

      File(
        '${audioDirectory.path}/${AudioFileNaming.fileNameFor(1, 1, 'mp3')}',
      ).writeAsBytesSync([1]);
      await playback.play();
      await tester.pump();
      await tester.pumpAndSettle();
      final parked = offset(tester);

      final ext = tester.widget<ListView>(find.byType(ListView)).itemExtent!;
      await tester.drag(find.byType(ListView), Offset(0, -ext * 1.5));
      await tester.pump();
      await tester.pump(turnSettle);
      expect(offset(tester), greaterThan(parked + ext));

      // Tap to pause, tap to resume: a deliberate re-sync, so the next
      // position tick pulls the list back onto the recited ayah.
      await tapMiddle(tester);
      await tapMiddle(tester);
      (playback.engine as FakeAudioPlayerEngine).firePosition(
        const Duration(seconds: 1),
      );
      await tester.pumpAndSettle();
      expect(offset(tester), moreOrLessEquals(parked, epsilon: ext * 0.05));
    },
  );

  testWidgets(
    'wraps each page in AyahHighlightLayer, the same as the paginated view, so the playing ayah highlights here too',
    (tester) async {
      // Before this, the continuous list built a bare `QuranPageImage` per
      // page with no highlight layer around it at all — this would have
      // found none.
      await pumpReader(tester, initialPage: 10);
      await tapAutoScrollButton(tester);

      expect(find.byType(AyahHighlightLayer), findsWidgets);
    },
  );

  // ---- audio during a session -----------------------------------------

  /// Pre-writes every file page 10's Download Amount (Page, the default)
  /// range needs, so `_ensureDownloaded` never touches the filesystem
  /// asynchronously mid-test: a widget test's fake-async zone never resumes
  /// a real `File.writeAsBytes` await, so exercising a genuine download here
  /// would hang forever rather than exercise anything about Auto Scroll
  /// itself.
  void preDownloadPage10Audio() {
    final page = repository.getPage(10);
    final range = DownloadRange.forAmount(
      DownloadAmount.page,
      surah: page.startSurahId,
      ayah: page.startAyahNumber,
      quranMetadata: repository,
    );
    // Every page's Download Amount range this test exercises stays within
    // one surah — good enough here without walking surah boundaries the way
    // `GappedDownloadStrategy` itself does.
    assert(range.startSurah == range.endSurah);
    audioDirectory.createSync(recursive: true);
    for (var ayah = range.startAyah; ayah <= range.endAyah; ayah++) {
      File(
        '${audioDirectory.path}/${AudioFileNaming.fileNameFor(range.startSurah, ayah, 'mp3')}',
      ).writeAsBytesSync([1]);
    }
  }

  testWidgets(
    'pressing Play starts audio while a session is actively scrolling',
    (tester) async {
      preDownloadPage10Audio();
      await pumpReader(tester, initialPage: 10);
      await tapAutoScrollButton(tester);

      // The floating quick action is the reader's Play control while the
      // reciter bar is out of the tree (see `ImmersiveQuickActions`).
      await tester.tap(find.byTooltip('Play recitation'));
      await tester.pump();
      await tester.pump();
      await tester.pump();

      expect(playback.state, PlaybackState.playing);
    },
  );

  testWidgets(
    'Play stays reachable through a paused session — the bar never fades '
    'from under it',
    (tester) async {
      // What this guards: a paused session once let the bar fade from under
      // it, leaving Play unreachable behind the pause/resume detector. With
      // no auto-hide (see `ReaderChromeController`), the bar — and Play on
      // it — stays exactly as reachable as it was the moment the session
      // paused.
      preDownloadPage10Audio();
      await pumpReader(tester, initialPage: 10);
      await tapAutoScrollButton(tester);

      // The middle tap pauses in landscape; back to portrait, where the bar
      // and its Play control live — a rotation leaves the session paused.
      await rotateTo(tester, landscape);
      await tapMiddle(tester);
      await rotateTo(tester, portrait);
      expect(
        currentPage(tester),
        10,
        reason: 'the round trip must not lose the page Play recites',
      );
      final held = offset(tester);
      expect(barInFrame(tester), isTrue);
      await tester.pump(const Duration(seconds: 6)); // past the old delay
      await tester.pump(barTransition);
      expect(offset(tester), held, reason: 'the session is paused');
      expect(barInFrame(tester), isTrue);
      expect(playback.state, isNot(PlaybackState.playing));

      await tester.tap(find.byTooltip('Play recitation'));
      await tester.pump();
      await tester.pump();
      await tester.pump();

      expect(playback.state, PlaybackState.playing);
    },
  );
}
