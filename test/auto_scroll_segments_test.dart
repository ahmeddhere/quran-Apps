// Auto Scroll under a Khatma (Scrolling) mode that reads by a unit: a session
// travels only to the end of the unit it is in, stops itself there, and
// offers a "Next …" button that carries the reader into the one after it.
//
// Nothing here uses pumpAndSettle while a session is running: the drive is a
// live animation with minutes left to run, so every step pumps an explicit
// slice of time instead.

import 'dart:io';

import 'package:flutter/gestures.dart' show kDoubleTapTimeout;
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
import 'package:quran_app/features/quran/presentation/widgets/reader_top_bar.dart';
import 'package:quran_app/features/reading_progress/data/reading_progress_repository_impl.dart';
import 'package:quran_app/features/reading_progress/presentation/reading_progress_provider.dart';
import 'package:quran_app/features/settings/data/app_settings.dart';
import 'package:quran_app/features/settings/data/reading_preferences_repository_impl.dart';
import 'package:quran_app/features/settings/data/settings_repository_impl.dart';
import 'package:quran_app/features/settings/domain/scrolling_mode.dart';
import 'package:quran_app/features/settings/domain/settings_repository.dart';
import 'package:quran_app/features/settings/presentation/reading_preferences_provider.dart';
import 'package:quran_app/features/settings/presentation/settings_labels.dart';
import 'package:quran_app/features/settings/presentation/theme_provider.dart';
import 'package:quran_app/features/tags/domain/tag_repository.dart';
import 'package:quran_app/features/translation/presentation/translation_provider.dart';
import 'package:quran_app/l10n/l10n.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'support/build_test_audio_download_controller.dart';
import 'support/build_test_playback_state_repository.dart';
import 'support/fake_bookmark_repository.dart';
import 'support/fake_tag_repository.dart';
import 'support/fake_translation_repository.dart';
import 'support/fake_word_note_repository.dart';
import 'support/reader_screen_providers.dart';

/// The English strings — what every widget here shows, pumped without an
/// explicit locale.
final AppLocalizations english = lookupAppLocalizations(const Locale('en'));

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const Size portrait = Size(800, 1000);
  const Size landscape = Size(1000, 800);

  /// The bars' own fade, waited out after a tap that moves them.
  const Duration barTransition = Duration(milliseconds: 400);

  late Database db;
  late QuranMetadataRepositoryImpl metadataRepository;
  late ReadingPreferencesProvider preferences;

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
  });

  tearDownAll(() async => db.close());

  Future<void> pumpReader(
    WidgetTester tester, {
    required int initialPage,
    required ScrollingMode mode,
    Size size = portrait,
  }) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = size;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final repository = ReadingPreferencesRepositoryImpl(prefs);
    // Seeded as the reader's saved mode rather than switched to after the
    // screen is up, so no boundary snap fires and the session under test
    // starts from exactly the page asked for.
    await repository.setScrollingMode(mode);
    preferences = ReadingPreferencesProvider(
      repository,
      initialPageType: repository.getPageType(),
      initialShowPageInfo: repository.getShowPageInfo(),
      initialDisplayMarkerPopups: repository.getDisplayMarkerPopups(),
      initialHighlightBookmarks: repository.getHighlightBookmarks(),
      initialVolumeKeyNavigation: repository.getVolumeKeyNavigation(),
      initialScrollingMode: repository.getScrollingMode(),
      initialAutoScrollSpeed: repository.getAutoScrollSpeed(),
    );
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
          Provider<TagRepository>.value(value: FakeTagRepository()),
          Provider<WordNoteRepository>.value(value: FakeWordNoteRepository()),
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
          ChangeNotifierProvider(
            create: (_) => BookmarkProvider(FakeBookmarkRepository()),
          ),
          ChangeNotifierProvider(
            create: (_) => ThemeProvider(
              SettingsRepositoryImpl(prefs),
              initialMode: AppThemeMode.system,
            ),
          ),
          ChangeNotifierProvider<ReadingPreferencesProvider>.value(
            value: preferences,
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

  /// The chrome fades on its own countdown in every orientation now, so a
  /// test that needs a bar button has to check first, not assume the shape
  /// of the window says anything about whether it is currently up.
  ///
  /// Measured on the menu button itself, not on `ReaderTopBar`'s own type: the
  /// bar's outermost render object *is* the slide's translation node, and a
  /// translation node's own rect is reported before its own offset is
  /// applied — only a descendant painted inside it shows the true position.
  ///
  /// Landscape carries no `ReaderTopBar` at all (its chrome is the floating
  /// quick-action buttons alone) — there, visibility is read off whether the
  /// auto-scroll button can still be tapped instead.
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

  Future<void> revealBarsIfHidden(WidgetTester tester) async {
    if (barInFrame(tester)) return;
    await tester.tapAt(const Offset(20, 200));
    await tester.pump();
    // In landscape the reveal tap lands inside the edge strip, which also
    // hosts the speed-zone double-tap recognizer — so this single tap is
    // held in the gesture arena until Flutter is sure a second one is not
    // coming, and only resolves (and starts the slide) after that wait.
    // Giving the slide its own separate pump afterward, rather than folding
    // both waits into one call, is what lets it actually finish: a combined
    // pump can spend nearly all of itself on the arena wait and hand the
    // animation, which has only just started when the call ends, almost no
    // time within that same call.
    await tester.pump(kDoubleTapTimeout + const Duration(milliseconds: 50));
    await tester.pump(barTransition);
  }

  /// Runs a live session forward in slices until [finder] matches, rather
  /// than pumping a guessed span: how long a unit's last stretch takes
  /// depends on the page's own height, which the window's shape decides — a
  /// landscape page is not the same number of pixels as a portrait one.
  Future<void> pumpUntilFound(
    WidgetTester tester,
    Finder finder, {
    Duration slice = const Duration(seconds: 5),
    int slices = 60,
  }) async {
    for (var i = 0; i < slices && finder.evaluate().isEmpty; i++) {
      await tester.pump(slice);
    }
    await tester.pump(barTransition);
  }

  /// The floating auto-scroll button, whichever of its two states
  /// The reader's one Auto Scroll control — the floating button bottom-right
  /// of the page (see `ImmersiveQuickActions`), which both starts and ends a
  /// session with the same tap.
  Future<void> tapAutoScrollButton(WidgetTester tester) async {
    await revealBarsIfHidden(tester);
    await tester.pump(barTransition);
    await tester.tap(autoScrollButtonFinder());
    await tester.pump();
    await tester.pump(barTransition);
  }

  Finder nextButton(ScrollingMode mode) => find.text(mode.nextLabel(english));

  testWidgets("a session stops at the end of its Juz' and offers the next", (
    tester,
  ) async {
    // Juz' 1 runs pages 1-21, so a session started on 21 has only the rest of
    // that page to travel before it is out of Juz'.
    await pumpReader(tester, initialPage: 21, mode: ScrollingMode.juz);
    await tapAutoScrollButton(tester);
    await pumpUntilFound(tester, nextButton(ScrollingMode.juz));

    expect(nextButton(ScrollingMode.juz), findsOneWidget);
    // It stopped rather than running on into Juz' 2.
    expect(find.text('page 22'), findsNothing);
    // The end-of-Mushaf toast belongs to a different ending entirely.
    expect(find.byType(SnackBar), findsNothing);
  });

  testWidgets("Non-stop: a session reads on past the end of a Juz'", (
    tester,
  ) async {
    await pumpReader(tester, initialPage: 21, mode: ScrollingMode.continuous);
    await tapAutoScrollButton(tester);
    await pumpUntilFound(tester, find.text('page 23'));

    // Ran straight through the Juz' 1/2 boundary on page 21 without stopping.
    expect(find.text('page 23'), findsOneWidget);
    for (final mode in ScrollingMode.values) {
      expect(nextButton(mode), findsNothing, reason: mode.name);
    }
    await tapAutoScrollButton(tester);
  });

  testWidgets('the Next button carries the reader into the next unit', (
    tester,
  ) async {
    await pumpReader(tester, initialPage: 21, mode: ScrollingMode.juz);
    await tapAutoScrollButton(tester);
    await pumpUntilFound(tester, nextButton(ScrollingMode.juz));

    await tester.tap(nextButton(ScrollingMode.juz));
    await tester.pump();
    await tester.pump(barTransition);

    // No jump: the offer is spent and the session just reads on through
    // the old boundary into Juz' 2.
    expect(nextButton(ScrollingMode.juz), findsNothing);
    await pumpUntilFound(tester, find.text('page 22'));
    expect(find.text('page 22'), findsOneWidget);
    await tapAutoScrollButton(tester);
  });

  testWidgets("a hand drag cannot scroll past the Juz' end until Next", (
    tester,
  ) async {
    await pumpReader(tester, initialPage: 21, mode: ScrollingMode.juz);
    await tapAutoScrollButton(tester);
    await pumpUntilFound(tester, nextButton(ScrollingMode.juz));

    // Pushing on past the end — a long drag and a fling — goes nowhere.
    await tester.drag(find.byType(ListView), const Offset(0, -1500));
    await tester.pump();
    await tester.fling(find.byType(ListView), const Offset(0, -800), 4000);
    await tester.pumpAndSettle();

    expect(find.text('page 22'), findsNothing);
    // The offer is still the way on.
    expect(nextButton(ScrollingMode.juz), findsOneWidget);

    await tester.tap(nextButton(ScrollingMode.juz));
    await tester.pump();
    await tester.pump(barTransition);
    expect(nextButton(ScrollingMode.juz), findsNothing);
    await pumpUntilFound(tester, find.text('page 22'));
    expect(find.text('page 22'), findsOneWidget);
    await tapAutoScrollButton(tester);
  });

  testWidgets('the Next button floats where it is dragged, and still works', (
    tester,
  ) async {
    await pumpReader(tester, initialPage: 21, mode: ScrollingMode.juz);
    await tapAutoScrollButton(tester);
    await pumpUntilFound(tester, nextButton(ScrollingMode.juz));
    final screen = tester.view.physicalSize / tester.view.devicePixelRatio;

    final before = tester.getCenter(nextButton(ScrollingMode.juz));
    await tester.drag(nextButton(ScrollingMode.juz), const Offset(-60, -200));
    await tester.pump();
    final after = tester.getCenter(nextButton(ScrollingMode.juz));
    // Moved with the finger (less the drag's touch slop), and no page turned.
    expect(after.dy, lessThan(before.dy - 150));
    expect(after.dx, lessThan(before.dx - 30));
    expect(find.text('page 22'), findsNothing);

    // Dragged far past the screen's edge, it stops at the edge.
    await tester.drag(nextButton(ScrollingMode.juz), const Offset(-2000, 0));
    await tester.pump();
    final rect = tester.getRect(
      find.ancestor(
        of: nextButton(ScrollingMode.juz),
        matching: find.byType(FilledButton),
      ),
    );
    expect(rect.left, greaterThanOrEqualTo(0));
    expect(rect.right, lessThanOrEqualTo(screen.width));

    // A tap where it now floats still lets the reader on.
    await tester.tap(nextButton(ScrollingMode.juz));
    await tester.pump();
    await tester.pump(barTransition);
    expect(nextButton(ScrollingMode.juz), findsNothing);
    await tapAutoScrollButton(tester);
  });

  testWidgets('resuming from the Next button reads on into the new unit', (
    tester,
  ) async {
    await pumpReader(tester, initialPage: 21, mode: ScrollingMode.juz);
    await tapAutoScrollButton(tester);
    await pumpUntilFound(tester, nextButton(ScrollingMode.juz));
    await tester.tap(nextButton(ScrollingMode.juz));
    await tester.pump();
    await tester.pump(barTransition);

    // The session picked its pace back up rather than sitting still.
    await pumpUntilFound(tester, find.text('page 22'));
    expect(find.text('page 22'), findsOneWidget);
    // ...and not so far that it left Juz' 2, which runs to page 41.
    expect(nextButton(ScrollingMode.juz), findsNothing);
  });

  testWidgets('a unit whose end is a shared page still stops on it', (
    tester,
  ) async {
    // Jalad Jumca runs pages 1-88 and Jalad Sabti opens on 88 — they share
    // that page, and on it `ReadingSegments.containing` answers with Sabti.
    // A session travelling out of Jumca must still stop there rather than
    // being handed Sabti's far end the moment it crosses onto the shared
    // page — which is exactly what the pinned segment is for.
    await pumpReader(tester, initialPage: 87, mode: ScrollingMode.jalad);
    await tapAutoScrollButton(tester);
    await pumpUntilFound(tester, nextButton(ScrollingMode.jalad));

    expect(nextButton(ScrollingMode.jalad), findsOneWidget);
    expect(find.text('page 88'), findsOneWidget);
    expect(find.text('page 89'), findsNothing);
  });

  testWidgets('the last unit of the Mushaf ends the session, with no next', (
    tester,
  ) async {
    // Juz' 30 runs to page 604: there is no next unit to offer, so this is
    // the end of the Mushaf and says so.
    await pumpReader(
      tester,
      initialPage: Mushaf.lastPage,
      mode: ScrollingMode.juz,
    );
    await tapAutoScrollButton(tester);
    // The toast has a life of its own (four seconds), so this waits for it
    // rather than pumping past it the way the Next-button cases can.
    await pumpUntilFound(
      tester,
      find.text('Auto-scroll stopped — end of the Mushaf'),
      // Checked once a second: the toast lives four, so a coarser slice
      // could step straight over it.
      slice: const Duration(seconds: 1),
      slices: 400,
    );

    expect(nextButton(ScrollingMode.juz), findsNothing);
    expect(
      find.text('Auto-scroll stopped — end of the Mushaf'),
      findsOneWidget,
    );
  });

  testWidgets('the offer survives a rotation into landscape', (tester) async {
    await pumpReader(tester, initialPage: 21, mode: ScrollingMode.juz);
    await tapAutoScrollButton(tester);
    await pumpUntilFound(tester, nextButton(ScrollingMode.juz));
    expect(nextButton(ScrollingMode.juz), findsOneWidget);

    tester.view.physicalSize = landscape;
    await tester.pump();
    await tester.pump(barTransition);

    // Landscape hides both bars behind a side-tap toggle; the way forward is
    // not allowed to go with them.
    expect(nextButton(ScrollingMode.juz), findsOneWidget);
    await tester.tap(nextButton(ScrollingMode.juz));
    await tester.pump();
    await tester.pump(barTransition);
    expect(nextButton(ScrollingMode.juz), findsNothing);
    await pumpUntilFound(tester, find.text('page 22'));
    expect(find.text('page 22'), findsOneWidget);
  });

  testWidgets('a session started in landscape stops at the same boundary', (
    tester,
  ) async {
    await pumpReader(
      tester,
      initialPage: 21,
      mode: ScrollingMode.juz,
      size: landscape,
    );
    await tapAutoScrollButton(tester);
    expect(find.text('page 21'), findsOneWidget);
    await pumpUntilFound(tester, nextButton(ScrollingMode.juz));

    expect(nextButton(ScrollingMode.juz), findsOneWidget);
    expect(find.text('page 22'), findsNothing);
  });

  testWidgets('pausing by hand raises no offer — only reaching the end does', (
    tester,
  ) async {
    await pumpReader(tester, initialPage: 21, mode: ScrollingMode.juz);
    await tapAutoScrollButton(tester);
    await tester.pump(const Duration(seconds: 2));

    // A tap on the middle of the page pauses where it stands.
    await tester.tapAt(const Offset(200, 400));
    await tester.pump();
    await tester.pump(kDoubleTapTimeout + const Duration(milliseconds: 50));

    expect(nextButton(ScrollingMode.juz), findsNothing);
  });

  testWidgets(
    'switching to another mode while stopped at a shared boundary lets the '
    'session read on',
    (tester) async {
      await pumpReader(tester, initialPage: 21, mode: ScrollingMode.juz);
      await tapAutoScrollButton(tester);
      await pumpUntilFound(tester, nextButton(ScrollingMode.juz));
      expect(nextButton(ScrollingMode.juz), findsOneWidget);

      // Page 21 is also a Xisbi boundary (Juz' 1 ends where a Xisbi does),
      // so this is not a re-seat — the session is simply resumed toward the
      // new unit's own end.
      await preferences.setScrollingMode(ScrollingMode.xisbi);
      await tester.pump();
      await tester.pump(barTransition);

      expect(nextButton(ScrollingMode.juz), findsNothing);
    },
  );
}
