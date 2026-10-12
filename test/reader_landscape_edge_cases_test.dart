import 'dart:io';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_remix/flutter_remix.dart';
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

  const Size portrait = Size(400, 800);
  const Size landscape = Size(800, 400);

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
    Size size = portrait,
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

  Future<void> rotateTo(WidgetTester tester, Size size) async {
    tester.view.physicalSize = size;
    await tester.pump();
    await tester.pump();
  }

  Future<void> doubleTapAt(WidgetTester tester, Offset position) async {
    await tester.tapAt(position);
    await tester.pump(const Duration(milliseconds: 50));
    await tester.tapAt(position);
    await tester.pump();
  }

  double offset(WidgetTester tester) => tester
      .state<ScrollableState>(find.byType(Scrollable).first)
      .position
      .pixels;

  // The floating auto-scroll button, whichever of its two states
  // (`ImmersiveQuickActions`'s tooltip reads "Auto-scroll" when idle and
  // "Stop auto-scroll" once a session is running) is currently on screen —
  // so one finder starts a session and ends it.
  Finder autoScrollButtonFinder() => find.byWidgetPredicate(
    (widget) =>
        widget is Tooltip &&
        (widget.message == 'Auto-scroll' ||
            widget.message == 'Stop auto-scroll'),
  );

  // Both bars slide together off the same controller in Auto Scroll and in
  // all of landscape, so the top bar's own travelled position stands in for
  // the pair.
  //
  // Measured on the menu icon *inside* the bar, not on `ReaderTopBar`'s own
  // type: the bar's outermost render object *is* the slide's translation
  // node, and a translation node's own rect is reported before its own
  // offset is applied — only a descendant painted inside it shows the true,
  // travelled position.
  //
  // Landscape carries no `ReaderTopBar` at all (its chrome is the floating
  // quick-action buttons alone) — there, visibility is read off whether the
  // auto-scroll button can still be tapped instead.
  bool barInFrame(WidgetTester tester) {
    if (find.byType(ReaderTopBar).evaluate().isNotEmpty) {
      return tester
              .getRect(
                find.descendant(
                  of: find.byType(ReaderTopBar),
                  matching: find.byTooltip('Index and menu'),
                ),
              )
              .top >=
          0;
    }
    return !tester
        .widget<IgnorePointer>(
          find
              .ancestor(
                of: autoScrollButtonFinder(),
                matching: find.byType(IgnorePointer),
              )
              .first,
        )
        .ignoring;
  }

  // A single tap deep inside the left edge strip. In paginated reading this
  // turns the page; in Auto Scroll's landscape view it toggles both bars
  // (see `_toggleLandscapeBars`).
  Future<void> tapLeftEdge(WidgetTester tester) async {
    await tester.tapAt(const Offset(20, 200));
    await tester.pump();
    // The edge strip also hosts the speed-zone double-tap recognizer, so
    // this single tap is held in the gesture arena until Flutter is sure a
    // second one is not coming, and only resolves (starting the slide)
    // after that wait — a separate pump afterward, rather than folding both
    // waits into one call, is what lets the slide actually finish within
    // the time given it.
    await tester.pump(kDoubleTapTimeout + const Duration(milliseconds: 50));
    await tester.pump(const Duration(milliseconds: 400));
  }

  // A tap in the middle of the page. In landscape paginated reading this is
  // the show/hide toggle for both bars, same as a side strip — see
  // `_onPaginatedPageTap`, which falls through to `_toggleLandscapeBars`
  // once there is no selection to clear.
  Future<void> tapCentre(WidgetTester tester) async {
    final size = tester.view.physicalSize / tester.view.devicePixelRatio;
    await tester.tapAt(Offset(size.width / 2, size.height / 2));
    await tester.pump();
    await tester.pump(kDoubleTapTimeout + const Duration(milliseconds: 50));
    await tester.pump(const Duration(milliseconds: 400));
  }

  // The bar is an immersive overlay that fades on its own after a few
  // seconds in every orientation now, so a test that needs a bar button has
  // to bring it back first if it has already faded. A plain tap on the page
  // does this in portrait; in landscape the edge strips do the same job.
  Future<void> revealBarsIfHidden(WidgetTester tester) async {
    if (barInFrame(tester)) return;
    final size = tester.view.physicalSize / tester.view.devicePixelRatio;
    if (size.width <= size.height) {
      await tapCentre(tester);
    } else {
      await tapLeftEdge(tester);
    }
  }

  /// The reader's one Auto Scroll control — the floating button bottom-right
  /// of the page (see `ImmersiveQuickActions`), which both starts and ends a
  /// session with the same tap.
  Future<void> tapAutoScrollButton(WidgetTester tester) async {
    await revealBarsIfHidden(tester);
    await tester.tap(autoScrollButtonFinder());
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
  }

  testWidgets(
    'landscape: double tap right edge speeds up a session started in landscape',
    (tester) async {
      await pumpReader(tester, initialPage: 10, size: landscape);
      await tapAutoScrollButton(tester);
      await tester.pump(const Duration(seconds: 1));

      final before = offset(tester);
      await tester.pump(const Duration(seconds: 2));
      final baselineDelta = offset(tester) - before;

      await doubleTapAt(tester, const Offset(790, 200));
      expect(
        find.byIcon(FlutterRemix.skip_forward_line),
        findsOneWidget,
        reason: 'arrow should show after double tap on right edge in landscape',
      );

      final after = offset(tester);
      await tester.pump(const Duration(seconds: 2));
      final fasterDelta = offset(tester) - after;

      expect(
        fasterDelta,
        greaterThan(baselineDelta),
        reason: 'right edge should speed up travel in landscape',
      );
    },
  );

  testWidgets('landscape after rotation: double tap edges still change speed', (
    tester,
  ) async {
    await pumpReader(tester, initialPage: 10);
    await tapAutoScrollButton(tester);
    await tester.pump(const Duration(seconds: 1));

    await rotateTo(tester, landscape);
    await tester.pump(const Duration(milliseconds: 300));

    final before = offset(tester);
    await tester.pump(const Duration(seconds: 2));
    final baselineDelta = offset(tester) - before;

    await doubleTapAt(tester, const Offset(790, 200));
    expect(
      find.byIcon(FlutterRemix.skip_forward_line),
      findsOneWidget,
      reason: 'arrow should show after rotating then double tapping',
    );

    final after = offset(tester);
    await tester.pump(const Duration(seconds: 2));
    final fasterDelta = offset(tester) - after;

    expect(
      fasterDelta,
      greaterThan(baselineDelta),
      reason: 'speed should still change after rotation',
    );
  });

  testWidgets('multiple rotations in a row keep double-tap speed working', (
    tester,
  ) async {
    await pumpReader(tester, initialPage: 10);
    await tapAutoScrollButton(tester);

    await rotateTo(tester, landscape);
    await rotateTo(tester, portrait);
    await rotateTo(tester, landscape);
    await rotateTo(tester, portrait);
    await rotateTo(tester, landscape);
    await tester.pump(const Duration(milliseconds: 300));

    final before = offset(tester);
    await tester.pump(const Duration(seconds: 2));
    final baselineDelta = offset(tester) - before;

    await doubleTapAt(tester, const Offset(790, 200));
    expect(find.byIcon(FlutterRemix.skip_forward_line), findsOneWidget);

    final after = offset(tester);
    await tester.pump(const Duration(seconds: 2));
    final fasterDelta = offset(tester) - after;

    expect(fasterDelta, greaterThan(baselineDelta));
  });

  testWidgets(
    'landscape paginated: a tap anywhere on the page toggles the bars — '
    'a swipe is what turns the page',
    (tester) async {
      await pumpReader(tester, initialPage: 10, size: landscape);

      int currentPage() {
        for (var page = Mushaf.firstPage; page <= Mushaf.lastPage; page++) {
          if (find.text('page $page').evaluate().isNotEmpty) return page;
        }
        fail('no page number found');
      }

      // Opens with a reveal, the same as a rotation gets elsewhere — and,
      // with no auto-hide any more (see `ReaderChromeController`), stays up
      // until the reader puts it away.
      expect(currentPage(), 10);
      expect(barInFrame(tester), isTrue);
      await tester.pump(const Duration(seconds: 4));
      await tester.pumpAndSettle();
      expect(barInFrame(tester), isTrue, reason: 'no countdown hides them');
      await tapCentre(tester);
      expect(barInFrame(tester), isFalse, reason: 'a middle tap does');

      // Every side strip is the bars' toggle now, reading included — see
      // `_edgeTapTogglesBars` ("Auto Scroll's landscape view always worked
      // like this; the rest of landscape now matches it"). An edge tap never
      // turns the page.
      await tester.tapAt(const Offset(790, 200));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(
        barInFrame(tester),
        isTrue,
        reason: 'the right edge brings the bars back',
      );
      expect(currentPage(), 10, reason: 'an edge tap never turns the page');

      await tester.tapAt(const Offset(20, 200));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(
        barInFrame(tester),
        isFalse,
        reason: 'the left edge hides them again',
      );
      expect(currentPage(), 10);

      // A tap in the middle of the page works the same toggle once it has
      // no selection to clear — see `_onPaginatedPageTap`.
      await tapCentre(tester);
      expect(
        barInFrame(tester),
        isTrue,
        reason: 'a middle tap brings the bars back too',
      );
      await tapCentre(tester);
      expect(
        barInFrame(tester),
        isFalse,
        reason: 'and the next middle tap hides them again',
      );

      // A horizontal swipe is what turns the leaf, exactly as in portrait.
      await tester.drag(find.byType(PageView), const Offset(600, 0));
      await tester.pumpAndSettle();
      expect(currentPage(), 11, reason: 'a swipe toward the right advances');

      await tester.drag(find.byType(PageView), const Offset(-600, 0));
      await tester.pumpAndSettle();
      expect(currentPage(), 10, reason: 'a swipe toward the left goes back');
    },
  );

  // ---- landscape with a true-edge inset (camera cutout / gesture nav bar) --
  testWidgets(
    'landscape with a left safe-area inset: double tap in the true-edge gap still changes speed',
    (tester) async {
      await pumpReader(tester, initialPage: 10, size: landscape);
      // A cutout/nav bar eating into the left 40 physical px (dpr=1, so also
      // 40 logical px) of an 800-wide landscape window.
      tester.view.padding = const FakeViewPadding(left: 40);
      addTearDown(() => tester.view.resetPadding());
      await tester.pump();
      await tester.pump();

      await tapAutoScrollButton(tester);
      // Speed up twice first (in-box right zone, well clear of the inset) so
      // there is a faster speed on hand to slow back down from — at the
      // default x1 a "slow down" correctly clamps and does nothing, which
      // would look identical to a broken gap catcher.
      await doubleTapAt(tester, const Offset(790, 200));
      await tester.pump(const Duration(milliseconds: 500));
      await doubleTapAt(tester, const Offset(790, 200));
      await tester.pump(const Duration(seconds: 1));

      final before = offset(tester);
      await tester.pump(const Duration(seconds: 2));
      final baselineDelta = offset(tester) - before;

      // Deep inside the true 40px inset strip, left of where the in-box
      // speed zone even starts.
      await doubleTapAt(tester, const Offset(10, 200));
      expect(
        find.byIcon(FlutterRemix.skip_back_line),
        findsOneWidget,
        reason:
            'a double tap inside the true-edge inset gap should still flash '
            'the arrow',
      );

      final after = offset(tester);
      await tester.pump(const Duration(seconds: 2));
      final slowerDelta = offset(tester) - after;

      expect(
        slowerDelta,
        lessThan(baselineDelta),
        reason:
            'the true-edge gap catcher should still reach the left speed '
            'zone under a real inset',
      );
    },
  );

  // ---- landscape Auto Scroll: the bars ride the running session ----------

  testWidgets(
    'landscape + Auto Scroll: the bars open showing and a running session '
    'keeps them up',
    (tester) async {
      await pumpReader(tester, initialPage: 10, size: landscape);
      await tapAutoScrollButton(tester);
      await tester.pump(const Duration(milliseconds: 300));
      expect(
        barInFrame(tester),
        isTrue,
        reason: 'the session opens showing them',
      );

      // A running session carries the reader's own place onward with no tap
      // to bring the indicators back if they faded, so nothing hides them
      // while it keeps moving.
      await tester.pump(const Duration(seconds: 5));
      expect(barInFrame(tester), isTrue);
    },
  );

  testWidgets(
    'landscape + Auto Scroll: a side tap can still hide the bars mid-session, '
    'and bring them back',
    (tester) async {
      await pumpReader(tester, initialPage: 10, size: landscape);
      await tapAutoScrollButton(tester);
      await tester.pump(const Duration(milliseconds: 300));
      expect(
        barInFrame(tester),
        isTrue,
        reason: 'the session opens showing them',
      );

      await tapLeftEdge(tester);
      await tester.pump(const Duration(milliseconds: 300));
      expect(barInFrame(tester), isFalse, reason: 'a side tap can hide them');

      // Once hidden by hand, nothing brings them back on its own.
      await tester.pump(const Duration(seconds: 5));
      expect(barInFrame(tester), isFalse);

      await tapLeftEdge(tester);
      await tester.pump(const Duration(milliseconds: 300));
      expect(
        barInFrame(tester),
        isTrue,
        reason: 'tapping the side again brings them back',
      );

      // And the session, still running, keeps them up rather than fading
      // them again on the usual countdown.
      await tester.pump(const Duration(seconds: 5));
      expect(barInFrame(tester), isTrue);
    },
  );

  testWidgets(
    'landscape + Auto Scroll: the middle still pauses, and the bars stay '
    'up until put away',
    (tester) async {
      await pumpReader(tester, initialPage: 10, size: landscape);
      await tapAutoScrollButton(tester);
      await tester.pump(const Duration(seconds: 1));
      // The session already opened with the bars showing.
      expect(barInFrame(tester), isTrue);

      final before = offset(tester);
      await tester.tapAt(const Offset(400, 200));
      await tester.pump();
      await tester.pump(kDoubleTapTimeout + const Duration(milliseconds: 50));

      expect(offset(tester), before, reason: 'a middle tap pauses the travel');
      expect(
        barInFrame(tester),
        isTrue,
        reason: 'pausing does not hide the bars outright',
      );

      // Paused, they still stay: there is no countdown to fade them on any
      // more (see `ReaderChromeController`), only the reader's own tap.
      await tester.pump(const Duration(seconds: 4));
      expect(
        barInFrame(tester),
        isTrue,
        reason: 'and stay once actually paused',
      );
    },
  );

  testWidgets(
    'rotating keeps a running Auto Scroll session\'s bars exactly as it '
    'found them',
    (tester) async {
      await pumpReader(tester, initialPage: 10);
      await tapAutoScrollButton(tester);
      await tester.pump(const Duration(seconds: 1));
      expect(
        barInFrame(tester),
        isTrue,
        reason: 'a running session keeps them up',
      );

      await rotateTo(tester, landscape);
      await tester.pump(const Duration(milliseconds: 300));
      expect(
        barInFrame(tester),
        isTrue,
        reason:
            'and keeps them up through a rotation, for as long as it '
            'keeps moving',
      );

      await rotateTo(tester, portrait);
      await tester.pump(const Duration(milliseconds: 300));
      expect(barInFrame(tester), isTrue);
    },
  );

  testWidgets('portrait + Auto Scroll is unchanged: the bars stay up', (
    tester,
  ) async {
    await pumpReader(tester, initialPage: 10);
    await tapAutoScrollButton(tester);
    await tester.pump(const Duration(seconds: 5));

    expect(barInFrame(tester), isTrue);
  });

  testWidgets(
    'landscape with a right safe-area inset: the true-edge gap tap still '
    'toggles the bars, never the page',
    (tester) async {
      await pumpReader(tester, initialPage: 10, size: landscape);
      tester.view.padding = const FakeViewPadding(right: 40);
      addTearDown(() => tester.view.resetPadding());
      await tester.pump();
      await tester.pump();

      int currentPage() {
        for (var page = Mushaf.firstPage; page <= Mushaf.lastPage; page++) {
          if (find.text('page $page').evaluate().isNotEmpty) return page;
        }
        fail('no page number found');
      }

      expect(currentPage(), 10);
      // Opens with a reveal, which stays until the reader puts it away (see
      // `ReaderChromeController`) — here with a middle tap.
      expect(barInFrame(tester), isTrue);
      await tester.pump(const Duration(seconds: 4));
      await tester.pumpAndSettle();
      expect(barInFrame(tester), isTrue, reason: 'no countdown hides them');
      await tapCentre(tester);
      expect(barInFrame(tester), isFalse);

      // Deep inside the true 40px right inset — the gap catcher there still
      // reaches the bars' toggle under a real inset, and still never turns
      // the page.
      await tester.tapAt(const Offset(790, 200));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(
        barInFrame(tester),
        isTrue,
        reason: 'the gap catcher brings the bars back',
      );
      expect(currentPage(), 10, reason: 'the gap catcher never turns the page');

      // A swipe still reaches the PageView underneath it, same as everywhere
      // else in landscape.
      await tester.drag(find.byType(PageView), const Offset(600, 0));
      await tester.pumpAndSettle();
      expect(currentPage(), 11);
    },
  );
}
