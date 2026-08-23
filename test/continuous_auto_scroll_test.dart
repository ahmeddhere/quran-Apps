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
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:quran_app/core/constants/mushaf.dart';
import 'package:quran_app/core/theme/app_theme.dart';
import 'package:quran_app/core/theme/app_tokens.dart';
import 'package:quran_app/features/audio/presentation/reciter_provider.dart';
import 'package:quran_app/features/bookmarks/presentation/bookmark_provider.dart';
import 'package:quran_app/features/quran/data/mushaf_page_store.dart';
import 'package:quran_app/features/quran/data/quran_database_data_source.dart';
import 'package:quran_app/features/quran/data/quran_metadata_repository_impl.dart';
import 'package:quran_app/features/quran/domain/quran_metadata_repository.dart';
import 'package:quran_app/features/quran/presentation/quran_reader_screen.dart';
import 'package:quran_app/features/quran/presentation/widgets/quran_page_image.dart';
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
    Size size = portrait,
  }) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = size;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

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
          ChangeNotifierProvider(
            create: (_) => ReciterProvider(SettingsRepositoryImpl(prefs)),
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

  /// The reader's one Auto Scroll control, in the top bar's action row.
  /// Taps whichever icon is currently showing, so it works to both start and
  /// end a session.
  Future<void> tapAutoScrollButton(WidgetTester tester) async {
    final off = find.byIcon(Icons.swipe_vertical_outlined);
    await tester.tap(
      off.evaluate().isEmpty ? find.byIcon(Icons.swipe_vertical) : off,
    );
    await tester.pump();
    await tester.pump(barTransition);
  }

  /// A tap on the middle of the page: pauses a running session, or resumes a
  /// paused one. Middle and edge taps share one detector now, so a plain tap
  /// only resolves once Flutter is sure a second one is not following —
  /// waited out here with a beat to spare past the double-tap window itself.
  Future<void> tapMiddle(WidgetTester tester) async {
    await tester.tapAt(const Offset(200, 400));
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

  double barOpacity(WidgetTester tester) =>
      tester.widget<AnimatedOpacity>(find.byType(AnimatedOpacity)).opacity;

  // ---- the one control ----------------------------------------------------

  testWidgets('the button is present but inactive in the paginated view', (
    tester,
  ) async {
    await pumpReader(tester, initialPage: 10);

    // Present, but inactive: nothing is running yet, and the paginated view
    // is exactly as it always was — no edge zones removed, no leaf-turning
    // changed — until the reader actually taps it.
    expect(find.byIcon(Icons.swipe_vertical_outlined), findsOneWidget);
    expect(find.byIcon(Icons.swipe_vertical), findsNothing);
    expect(find.byType(PageView), findsOneWidget);
    expect(find.byType(ListView), findsNothing);
  });

  testWidgets(
    'tapping the button shows the continuous view and starts travelling in '
    'one motion',
    (tester) async {
      await pumpReader(tester, initialPage: 10);
      await tapAutoScrollButton(tester);

      expect(find.byIcon(Icons.swipe_vertical), findsOneWidget);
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
      expect(find.byIcon(Icons.swipe_vertical_outlined), findsOneWidget);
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
      await tester.pump(const Duration(seconds: 1));

      final before = offset(tester);
      await tester.pump(const Duration(seconds: 2));
      final baselineDelta = offset(tester) - before;

      // Already at the slowest stop (1x) by default — a further "slow down"
      // must clamp there, not wrap around to the fastest one.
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
    'speed steps 1x -> 1.5x -> 2x, clamped at 2x rather than wrapping back '
    'to 1x',
    (tester) async {
      await pumpReader(tester, initialPage: 10);
      await tapAutoScrollButton(tester);
      await tester.pump(const Duration(seconds: 1));

      Future<double> deltaOverTwoSeconds() async {
        final before = offset(tester);
        await tester.pump(const Duration(seconds: 2));
        return offset(tester) - before;
      }

      final x1 = await deltaOverTwoSeconds();

      await doubleTapRightEdge(tester);
      final x1_5 = await deltaOverTwoSeconds();
      expect(x1_5, greaterThan(x1));

      await doubleTapRightEdge(tester);
      final x2 = await deltaOverTwoSeconds();
      expect(x2, greaterThan(x1_5));

      // A third tap up stays at 2x — there is no fourth stop to climb to.
      await doubleTapRightEdge(tester);
      final stillX2 = await deltaOverTwoSeconds();
      expect(stillX2, moreOrLessEquals(x2, epsilon: x2 * 0.1));
    },
  );

  testWidgets(
    'speed steps 2x -> 1.5x -> 1x, clamped at 1x rather than wrapping back '
    'to 2x',
    (tester) async {
      await pumpReader(tester, initialPage: 10);
      await tapAutoScrollButton(tester);
      // Two taps right, 1x -> 1.5x -> 2x, so there is a full descent
      // available to step back down through.
      await doubleTapRightEdge(tester);
      await doubleTapRightEdge(tester);
      await tester.pump(const Duration(seconds: 1));

      Future<double> deltaOverTwoSeconds() async {
        final before = offset(tester);
        await tester.pump(const Duration(seconds: 2));
        return offset(tester) - before;
      }

      final x2 = await deltaOverTwoSeconds();

      await doubleTapLeftEdge(tester);
      final x1_5 = await deltaOverTwoSeconds();
      expect(x1_5, lessThan(x2));

      await doubleTapLeftEdge(tester);
      final x1 = await deltaOverTwoSeconds();
      expect(x1, lessThan(x1_5));

      // A third tap down stays at 1x — there is no stop below it.
      await doubleTapLeftEdge(tester);
      final stillX1 = await deltaOverTwoSeconds();
      expect(stillX1, moreOrLessEquals(x1, epsilon: x1 * 0.1));
    },
  );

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
    'the 1x, 1.5x and 2x chips are on screen throughout a session, no hold '
    'required',
    (tester) async {
      await pumpReader(tester, initialPage: 10);

      // Not present before a session exists — there is nothing yet for a
      // speed to apply to.
      expect(find.widgetWithText(ChoiceChip, '1x'), findsNothing);

      await tapAutoScrollButton(tester);

      expect(find.widgetWithText(ChoiceChip, '1x'), findsOneWidget);
      expect(find.widgetWithText(ChoiceChip, '1.5x'), findsOneWidget);
      expect(find.widgetWithText(ChoiceChip, '2x'), findsOneWidget);

      // 1x is the session's own default, selected without the reader having
      // touched anything.
      expect(
        tester
            .widget<ChoiceChip>(find.widgetWithText(ChoiceChip, '1x'))
            .selected,
        isTrue,
      );

      // Still there, and still plainly tappable, once the reader pauses —
      // a hold was never part of reaching it.
      await tapMiddle(tester);
      expect(find.widgetWithText(ChoiceChip, '2x'), findsOneWidget);
    },
  );

  testWidgets(
    'tapping the 2x chip speeds a running session up immediately, no double '
    'tap needed',
    (tester) async {
      await pumpReader(tester, initialPage: 10);
      await tapAutoScrollButton(tester);
      await tester.pump(const Duration(seconds: 1));

      final before = offset(tester);
      await tester.pump(const Duration(seconds: 2));
      final x1Delta = offset(tester) - before;

      await tester.tap(find.widgetWithText(ChoiceChip, '2x'));
      await tester.pump();

      expect(
        tester
            .widget<ChoiceChip>(find.widgetWithText(ChoiceChip, '2x'))
            .selected,
        isTrue,
        reason: 'the tapped chip should read as selected at once',
      );

      final after = offset(tester);
      await tester.pump(const Duration(seconds: 2));
      final x2Delta = offset(tester) - after;

      expect(
        x2Delta,
        greaterThan(x1Delta),
        reason: 'the new speed should apply to the session already running',
      );
    },
  );

  testWidgets(
    'the chip a double tap lands on stays in step with the selector',
    (tester) async {
      await pumpReader(tester, initialPage: 10);
      await tapAutoScrollButton(tester);

      await doubleTapRightEdge(tester);
      await tester.pump();

      expect(
        tester
            .widget<ChoiceChip>(find.widgetWithText(ChoiceChip, '1.5x'))
            .selected,
        isTrue,
        reason: 'the edge double tap and the selector share one speed',
      );

      // Lets the double tap's own arrow-hide timer, and the gesture
      // recognizer's internal one, both run out before the test ends —
      // otherwise the framework flags them as still pending at teardown.
      await tester.pump(const Duration(seconds: 1));
    },
  );

  // ---- double-tap direction arrow --------------------------------------------

  testWidgets('a double tap on the right edge flashes a right-facing arrow', (
    tester,
  ) async {
    await pumpReader(tester, initialPage: 10);
    await tapAutoScrollButton(tester);

    expect(find.byIcon(Icons.keyboard_double_arrow_right), findsNothing);

    await doubleTapRightEdge(tester);
    await tester.pump();

    expect(find.byIcon(Icons.keyboard_double_arrow_right), findsOneWidget);
    expect(find.byIcon(Icons.keyboard_double_arrow_left), findsNothing);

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

    expect(find.byIcon(Icons.keyboard_double_arrow_left), findsOneWidget);
    expect(find.byIcon(Icons.keyboard_double_arrow_right), findsNothing);

    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('the direction arrow fades back out on its own', (tester) async {
    await pumpReader(tester, initialPage: 10);
    await tapAutoScrollButton(tester);

    await doubleTapRightEdge(tester);
    await tester.pump();
    expect(find.byIcon(Icons.keyboard_double_arrow_right), findsOneWidget);

    // Well past the arrow's own hold-and-fade schedule.
    await tester.pump(const Duration(seconds: 1));

    expect(find.byIcon(Icons.keyboard_double_arrow_right), findsNothing);
  });

  testWidgets('a plain tap in the middle never shows a direction arrow', (
    tester,
  ) async {
    await pumpReader(tester, initialPage: 10);
    await tapAutoScrollButton(tester);

    await tapMiddle(tester);

    expect(find.byIcon(Icons.keyboard_double_arrow_left), findsNothing);
    expect(find.byIcon(Icons.keyboard_double_arrow_right), findsNothing);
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
      expect(find.byIcon(Icons.swipe_vertical), findsOneWidget);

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
      // Paused immediately, so the position holds still while the list is
      // dragged and measured by hand below.
      await tapMiddle(tester);

      final imageHeight = itemExtent(tester);
      final bodyHeight = size.height - kToolbarHeight - AppSizes.hairline;
      final blankGap = imageHeight / Mushaf.linesPerPage * 1.25;
      final extent = bodyHeight + blankGap;

      // Each item is now sized to the *window*, the same as a paginated
      // page, so — unlike a plainer, margin-less list — the two are never
      // both fully on screen together for however tall the test's own
      // window is made. Dragged close to where the first ends and the
      // second begins instead, so both are at least partly built and the
      // gap between them can still be measured directly.
      await tester.drag(find.byType(ListView), Offset(0, -(extent - 200)));
      await tester.pump();
      await tester.pump(turnSettle);

      Rect rectFor(int pageNumber) => tester.getRect(
        find.byWidgetPredicate(
          (widget) =>
              widget is QuranPageImage && widget.pageNumber == pageNumber,
        ),
      );

      final firstPage = rectFor(1);
      final secondPage = rectFor(2);
      // The space between one scan and the next: the blank gap plus the
      // margin [QuranPageMetadata] wraps each page in — the first scan's own
      // slack below it, then the blank gap, then the second scan's slack
      // above it — since every page now carries the very same margin normal
      // reading shows it in, sized to the very same body height.
      final gap = secondPage.top - firstPage.bottom;

      final margin = bodyHeight - imageHeight;
      final expectedGap = blankGap + margin;
      expect(gap, moreOrLessEquals(expectedGap, epsilon: imageHeight * 0.02));

      // The blank gap by itself is kept tight — a fraction of a page's own
      // line height, not a full margin's worth — so consecutive pages read
      // as one continuous flow rather than a pause between separate sheets.
      expect(blankGap, lessThan(imageHeight * 0.15));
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

    expect(find.byIcon(Icons.bookmark_border), findsOneWidget);
    await tester.tap(find.byIcon(Icons.bookmark_border));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));

    expect(find.byIcon(Icons.bookmark), findsOneWidget);
  });

  testWidgets('dark mode still inverts the pages during a session', (
    tester,
  ) async {
    await pumpReader(tester, initialPage: 10);

    await tester.tap(find.byIcon(Icons.more_vert));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Dark Mode'));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(Switch).first);
    await tester.pumpAndSettle();
    await tester.tapAt(const Offset(20, 20));
    await tester.pumpAndSettle();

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

      // One "Juz'" on screen — from the current page's own margin, the same
      // [QuranPageMetadata] normal reading wraps every leaf in — and the
      // bar's Surah/page title exactly as it always is, with nothing of
      // Auto Scroll's own added to it.
      expect(find.textContaining("Juz'"), findsOneWidget);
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

      expect(barOpacity(tester), 1.0);
      expect(find.textContaining("Juz'"), findsOneWidget);
    },
  );

  testWidgets(
    'a paused session fades the bar the way manual scrolling always did',
    (tester) async {
      await pumpReader(tester, initialPage: 10);
      await tapAutoScrollButton(tester);
      await tapMiddle(tester);

      await tester.pump(const Duration(seconds: 4));

      expect(
        barOpacity(tester),
        0.0,
        reason:
            'a paused session is manual scrolling, so the immersive fade applies',
      );

      // A tap on the page brings it back — and, since the session is paused,
      // resumes it rather than merely revealing the bar.
      await tapMiddle(tester);
      await tester.pump();
      await tester.pump(barTransition);
      expect(barOpacity(tester), 1);
    },
  );
}
