// The reader's reaction to the "Khatma (Scrolling)" setting changing under
// it: it stays on the page it was on — only the unit's boundary moves.
//
// Plus the paginated view's own half of the mode: a unit's last page is as
// far forward as a turn goes, in either orientation. Landscape gets its own
// cases because that is where it is actually felt — the side strips there
// toggle the bars, so a swipe is the only way a leaf turns.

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

  late Database db;
  late QuranMetadataRepositoryImpl metadataRepository;
  late SharedPreferences prefs;
  late ReadingPreferencesProvider preferences;

  const Size landscape = Size(1000, 500);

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
    Size size = const Size(800, 1000),
    ScrollingMode? mode,
  }) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = size;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
    final repository = ReadingPreferencesRepositoryImpl(prefs);
    // Seeded as the reader's saved mode rather than switched to once the
    // screen is up, so the cases below open already reading by it.
    if (mode != null) await repository.setScrollingMode(mode);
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

  /// RTL: dragging toward the right is the turn onward — see the `reverse`
  /// note on the reader's own PageView.
  Future<void> swipeToNextPage(WidgetTester tester) async {
    await tester.drag(find.byType(PageView), const Offset(700, 0));
    await tester.pumpAndSettle();
  }

  Future<void> swipeToPreviousPage(WidgetTester tester) async {
    await tester.drag(find.byType(PageView), const Offset(-700, 0));
    await tester.pumpAndSettle();
  }

  Future<void> chooseMode(WidgetTester tester, ScrollingMode mode) async {
    await preferences.setScrollingMode(mode);
    await tester.pumpAndSettle();
  }

  testWidgets('opening the reader does not snap — the mode has not changed', (
    tester,
  ) async {
    await pumpReader(tester, initialPage: 30);
    expect(preferences.scrollingMode, ScrollingMode.juz);
    expect(find.text('page 30'), findsOneWidget);
  });

  testWidgets("switching to Juz' leaves the reader on the page it was on", (
    tester,
  ) async {
    // Page 30 is inside Juz' 2, which opens on page 22. Seeded on a
    // different mode so the switch below is an actual change.
    await pumpReader(tester, initialPage: 30, mode: ScrollingMode.jalad);
    await chooseMode(tester, ScrollingMode.juz);

    // Not pulled back to the head of the unit (22), nor to page 1.
    expect(find.text('page 30'), findsOneWidget);
  });

  testWidgets('switching to Xisbi or Jalad leaves the reader where it was', (
    tester,
  ) async {
    await pumpReader(tester, initialPage: 120);
    await chooseMode(tester, ScrollingMode.xisbi);
    expect(find.text('page 120'), findsOneWidget);

    await chooseMode(tester, ScrollingMode.jalad);
    expect(find.text('page 120'), findsOneWidget);
  });

  testWidgets('switching to a coarser unit leaves the reader where it was', (
    tester,
  ) async {
    await pumpReader(tester, initialPage: 30, mode: ScrollingMode.jalad);
    await chooseMode(tester, ScrollingMode.juz);
    await chooseMode(tester, ScrollingMode.sedexJuz);
    expect(find.text('page 30'), findsOneWidget);
  });

  testWidgets('a reader already on a boundary is left untouched', (
    tester,
  ) async {
    await pumpReader(tester, initialPage: 22);
    await chooseMode(tester, ScrollingMode.juz);

    expect(find.text('page 22'), findsOneWidget);
  });

  // ---- the paginated view stops at the unit's end --------------------------

  testWidgets("landscape: a swipe does not carry the reader out of its Juz'", (
    tester,
  ) async {
    // Juz' 1 runs pages 1-21, so page 21 is as far forward as this goes.
    await pumpReader(
      tester,
      initialPage: 21,
      size: landscape,
      mode: ScrollingMode.juz,
    );
    expect(find.text('page 21'), findsOneWidget);

    await swipeToNextPage(tester);

    expect(find.text('page 21'), findsOneWidget);
    expect(find.text('page 22'), findsNothing);
  });

  testWidgets('landscape: reaching the end of the unit offers the next one', (
    tester,
  ) async {
    await pumpReader(
      tester,
      initialPage: 20,
      size: landscape,
      mode: ScrollingMode.juz,
    );
    // The offer is not standing there a page early.
    expect(find.text(ScrollingMode.juz.nextLabel(english)), findsNothing);

    await swipeToNextPage(tester);

    expect(find.text('page 21'), findsOneWidget);
    expect(find.text(ScrollingMode.juz.nextLabel(english)), findsOneWidget);
  });

  testWidgets('landscape: Next turns on to the next page', (tester) async {
    await pumpReader(
      tester,
      initialPage: 21,
      size: landscape,
      mode: ScrollingMode.juz,
    );
    expect(find.text(ScrollingMode.juz.nextLabel(english)), findsOneWidget);

    await tester.tap(find.text(ScrollingMode.juz.nextLabel(english)));
    await tester.pumpAndSettle();

    // Turned on into Juz' 2, and the offer is spent.
    expect(find.text('page 22'), findsOneWidget);
    expect(find.text('page 21'), findsNothing);
    // Juz' 2 is not offering its own end from its first page.
    expect(find.text(ScrollingMode.juz.nextLabel(english)), findsNothing);
  });

  testWidgets("portrait: after Next, the swipe is held again at Juz' 2's end", (
    tester,
  ) async {
    await pumpReader(tester, initialPage: 21, mode: ScrollingMode.juz);
    await tester.tap(find.text(ScrollingMode.juz.nextLabel(english)));
    await tester.pumpAndSettle();
    expect(find.text('page 22'), findsOneWidget);

    // Juz' 2 runs pages 22-41: its own end still holds.
    tester.widget<PageView>(find.byType(PageView)).controller!.jumpToPage(40);
    await tester.pumpAndSettle();
    await swipeToNextPage(tester);
    expect(find.text('page 41'), findsOneWidget);
    expect(find.text(ScrollingMode.juz.nextLabel(english)), findsOneWidget);
  });

  testWidgets('landscape: turning back out of the unit is never barred', (
    tester,
  ) async {
    await pumpReader(
      tester,
      initialPage: 21,
      size: landscape,
      mode: ScrollingMode.juz,
    );

    await swipeToPreviousPage(tester);
    expect(find.text('page 20'), findsOneWidget);
    // Left the boundary, so the offer goes with it.
    expect(find.text(ScrollingMode.juz.nextLabel(english)), findsNothing);
  });

  testWidgets('landscape: Jalad stops on its own last page', (tester) async {
    // Jalad Jumca runs pages 1-88, sharing page 88 with Sabti, which opens
    // there — so the offer is the only way across it.
    await pumpReader(
      tester,
      initialPage: 87,
      size: landscape,
      mode: ScrollingMode.jalad,
    );

    await swipeToNextPage(tester);
    expect(find.text('page 88'), findsOneWidget);
    expect(find.text(ScrollingMode.jalad.nextLabel(english)), findsOneWidget);

    await swipeToNextPage(tester);
    expect(find.text('page 88'), findsOneWidget);
    expect(find.text('page 89'), findsNothing);

    await tester.tap(find.text(ScrollingMode.jalad.nextLabel(english)));
    await tester.pumpAndSettle();
    // Sabti opens on the page Jumca ended on, which the reader has in front
    // of them already: Next turns on to the page after it.
    expect(find.text('page 89'), findsOneWidget);
  });

  testWidgets("Non-stop: a swipe reads straight on into the next Juz'", (
    tester,
  ) async {
    await pumpReader(tester, initialPage: 21, mode: ScrollingMode.continuous);

    await swipeToNextPage(tester);

    expect(find.text('page 22'), findsOneWidget);
    // No unit, so nothing to offer.
    expect(find.text(ScrollingMode.juz.nextLabel(english)), findsNothing);
  });

  testWidgets('portrait stops at the same boundary', (tester) async {
    await pumpReader(tester, initialPage: 21, mode: ScrollingMode.juz);

    await swipeToNextPage(tester);

    expect(find.text('page 21'), findsOneWidget);
    expect(find.text(ScrollingMode.juz.nextLabel(english)), findsOneWidget);
  });

  testWidgets('the last unit of the Mushaf bars nothing', (tester) async {
    // Juz' 30 runs to page 604: there is no next unit, so there is nothing to
    // be held short of and no offer to raise.
    await pumpReader(
      tester,
      initialPage: 600,
      size: landscape,
      mode: ScrollingMode.juz,
    );

    await swipeToNextPage(tester);
    expect(find.text('page 601'), findsOneWidget);
    expect(find.text(ScrollingMode.juz.nextLabel(english)), findsNothing);
  });
}
