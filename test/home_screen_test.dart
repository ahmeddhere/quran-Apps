// Smoke test for the Mushaf index: verifies it loads against the real shipped
// database and surfaces the three tabs plus the browse actions.

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_remix/flutter_remix.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_app/app/app.dart';
import 'package:quran_app/app/dependencies.dart';
import 'package:quran_app/features/audio/data/playback_state_repository.dart';
import 'package:quran_app/features/home/presentation/widgets/juz_tab.dart';
import 'package:quran_app/features/quran/data/mushaf_page_store.dart';
import 'package:quran_app/features/quran/data/quran_database_data_source.dart';
import 'package:quran_app/features/quran/data/quran_metadata_repository_impl.dart';
import 'package:quran_app/features/quran/presentation/widgets/go_to_page_dialog.dart';
import 'package:quran_app/features/reading_progress/data/reading_progress_repository_impl.dart';
import 'package:quran_app/features/settings/data/app_settings.dart';
import 'package:quran_app/features/settings/data/reading_preferences_repository_impl.dart';
import 'package:quran_app/features/settings/data/settings_repository_impl.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'support/build_test_playback_state_repository.dart';
import 'support/fake_audio_download_repository.dart';
import 'support/fake_audio_downloader.dart';
import 'support/fake_bookmark_repository.dart';
import 'support/fake_free_space_provider.dart';
import 'support/fake_tag_repository.dart';
import 'support/fake_word_note_repository.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Database db;
  late QuranMetadataRepositoryImpl metadataRepository;

  setUpAll(() async {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    db = await databaseFactory.openDatabase(
      File('assets/quran.db').absolute.path,
      options: OpenDatabaseOptions(readOnly: true),
    );
    // Load here rather than inside testWidgets: the ffi database runs on a
    // real isolate, and testWidgets' FakeAsync zone would never let that
    // future complete.
    metadataRepository = QuranMetadataRepositoryImpl(
      QuranDatabaseDataSource(db),
    );
    await metadataRepository.load();
  });

  tearDownAll(() async => db.close());

  late SharedPreferences prefs;

  /// Wires the app against the real database and mock preferences.
  Future<void> pumpApp(WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
    final playback = buildTestAudioPlaybackService(metadataRepository);

    final dependencies = await AppDependencies.resolve(
      prefs: prefs,
      quranMetadata: metadataRepository,
      // Rendering a page needs an app support directory to cache into, which
      // `flutter test` has no platform channel behind; nothing reached from
      // the index screen draws one.
      pages: MushafPageStore.unavailable(),
      bookmarks: FakeBookmarkRepository(),
      tags: FakeTagRepository(),
      wordNotes: FakeWordNoteRepository(),
      readingProgress: ReadingProgressRepositoryImpl(prefs),
      settings: SettingsRepositoryImpl(prefs),
      appSettings: AppSettings(prefs),
      readingPreferences: ReadingPreferencesRepositoryImpl(prefs),
      playback: playback,
      playbackState: PlaybackStateRepository(playback),
      audioDownloader: FakeAudioDownloader(),
      freeSpaceProvider: FakeFreeSpaceProvider(1 << 40),
      audioDownloadRepository: FakeAudioDownloadRepository(),
      audioRoot: Directory.systemTemp,
    );

    await tester.pumpWidget(QuranApp(dependencies: dependencies));
    // Every provider is seeded during bootstrap, so there is no async load to
    // wait on and nothing spinning that would stop this from settling.
    await tester.pumpAndSettle();
  }

  /// Scrolls the Juz' tab's own list until [finder] is on screen. Every Juz'
  /// tile now carries its eight Maqra' up front, so the list runs far taller
  /// than the collapsed rows this tab used to have, and a target row further
  /// down is often not built yet.
  Future<void> scrollJuzListUntilVisible(WidgetTester tester, Finder finder) =>
      tester.scrollUntilVisible(
        finder,
        500,
        scrollable: find.descendant(
          of: find.byType(JuzTab),
          matching: find.byType(Scrollable),
        ),
      );

  testWidgets('shows the three Mushaf index tabs', (tester) async {
    await pumpApp(tester);

    expect(find.text('Quran'), findsOneWidget);
    expect(find.text('SURAHS'), findsOneWidget);
    expect(find.text("JUZ'"), findsOneWidget);
    expect(find.text('BOOKMARKS'), findsOneWidget);
  });

  testWidgets('the Surahs tab lists Surahs only', (tester) async {
    await pumpApp(tester);

    expect(find.text('Surah Al-Faatiha'), findsOneWidget);
    expect(find.text('Surah Al-Baqara'), findsOneWidget);
    expect(find.text('Makki – 7 verses'), findsOneWidget);

    // Juz' live in their own tab, never interleaved into the Surah list.
    expect(find.text("Juz' 1"), findsNothing);
    expect(find.text("Juz' 2"), findsNothing);
  });

  testWidgets("the Juz' tab lists the 30 parts with their start pages", (
    tester,
  ) async {
    await pumpApp(tester);
    await tester.tap(find.text("JUZ'"));
    await tester.pumpAndSettle();

    expect(find.text("Juz' 1"), findsOneWidget);
    await scrollJuzListUntilVisible(tester, find.text("Juz' 2"));
    expect(find.text("Juz' 2"), findsOneWidget);
    expect(find.text('Surah Al-Faatiha'), findsNothing);
  });

  testWidgets(
    "tapping a Juz' header still opens the reader on its first page",
    (tester) async {
      await pumpApp(tester);
      await tester.tap(find.text("JUZ'"));
      await tester.pumpAndSettle();

      await scrollJuzListUntilVisible(tester, find.text("Juz' 2"));
      await tester.tap(find.text("Juz' 2"));
      await tester.pumpAndSettle();

      expect(find.text('page 22'), findsOneWidget);
    },
  );

  testWidgets(
    "the Juz' tab shows every maqra up front, each tappable to its own page",
    (tester) async {
      await pumpApp(tester);
      await tester.tap(find.text("JUZ'"));
      await tester.pumpAndSettle();

      // No disclosure to open: a reader picking where to start a session is
      // choosing among the maqra, so the index shows them without a tap.
      expect(find.text("Maqra' 1"), findsOneWidget);
      expect(find.text("Maqra' 8"), findsOneWidget);
      // Juz' 1 never crosses a volume boundary, so its eight maqra share one
      // Jalad label rather than repeating it eight times.
      expect(find.text('Jalad Jumca'), findsOneWidget);

      await tester.tap(find.text("Maqra' 2"));
      await tester.pumpAndSettle();
      expect(find.text('page 5'), findsOneWidget);
    },
  );

  testWidgets('a Jalad label opens the reader on the volume\'s own page', (
    tester,
  ) async {
    await pumpApp(tester);
    await tester.tap(find.text("JUZ'"));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Jalad Jumca').first);
    await tester.pumpAndSettle();
    expect(find.text('page 1'), findsOneWidget);
  });

  testWidgets("a Juz' whose Jalad changes partway shows both volumes", (
    tester,
  ) async {
    await pumpApp(tester);
    await tester.tap(find.text("JUZ'"));
    await tester.pumpAndSettle();

    // Juz' 5 opens in Jumca and, from its fourth maqra' on, in Sabti — both
    // already on screen once scrolled to, with nothing to expand to see them.
    // Scoped to Juz' 5's own tile: several Juz' spend all eight maqra' in
    // Jumca, so its label appears on more than one tile once every Juz' is
    // showing its maqra' at once.
    final juz5 = find.byKey(const ValueKey(5));
    await scrollJuzListUntilVisible(tester, juz5);

    expect(
      find.descendant(of: juz5, matching: find.text('Jalad Jumca')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: juz5, matching: find.text('Jalad Sabti')),
      findsOneWidget,
    );
  });

  testWidgets('the Bookmarks tab starts empty', (tester) async {
    await pumpApp(tester);
    await tester.tap(find.text('BOOKMARKS'));
    await tester.pumpAndSettle();

    expect(find.text('Nothing saved yet'), findsOneWidget);
  });

  testWidgets('tapping a Surah opens the reader on its first page', (
    tester,
  ) async {
    await pumpApp(tester);

    // Al-Baqara, the second row, so it is on screen without scrolling.
    await tester.tap(find.text('Surah Al-Baqara'));
    await tester.pumpAndSettle();

    expect(find.text('page 2'), findsOneWidget);
  });

  testWidgets('"Go to page…" jumps the reader to the page entered', (
    tester,
  ) async {
    await pumpApp(tester);

    await tester.tap(find.byIcon(FlutterRemix.more_2_fill));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Go to page…'));
    await tester.pumpAndSettle();

    await tester.enterText(find.byKey(GoToPageDialog.pageFieldKey), '150');
    await tester.tap(find.widgetWithText(FilledButton, 'Go'));
    await tester.pumpAndSettle();

    expect(find.text('page 150'), findsOneWidget);
  });
  // ---- the ⋮ menu ---------------------------------------------------------

  /// Opens the index's menu and chooses a row.
  Future<void> tapMenuRow(WidgetTester tester, String label) async {
    await tester.tap(find.byIcon(FlutterRemix.more_2_fill));
    await tester.pumpAndSettle();
    await tester.tap(find.text(label));
    await tester.pumpAndSettle();
  }

  testWidgets('the menu offers Search, Go to page and Dark Mode', (
    tester,
  ) async {
    await pumpApp(tester);

    await tester.tap(find.byIcon(FlutterRemix.more_2_fill));
    await tester.pumpAndSettle();

    expect(find.text('Search'), findsOneWidget);
    expect(find.text('Go to page…'), findsOneWidget);
    expect(find.text('Dark Mode'), findsOneWidget);
  });

  testWidgets('Search opens the index’s own search field', (tester) async {
    await pumpApp(tester);
    await tapMenuRow(tester, 'Search');

    // The bar's field, not a second search screen stacked on the index.
    expect(find.text('Search surah or page'), findsOneWidget);
    expect(find.byType(TextField), findsOneWidget);
    expect(find.text('SURAHS'), findsOneWidget);

    // And it searches: results drop down over the tabs, and picking one opens
    // the reader there.
    await tester.enterText(find.byType(TextField), 'Baqara');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Surah Al-Baqara').last);
    await tester.pumpAndSettle();

    expect(find.text('page 2'), findsOneWidget);
  });

  testWidgets('"Dark Mode" flips the theme and persists it', (tester) async {
    await pumpApp(tester);
    expect(
      Theme.of(tester.element(find.byType(Scaffold).first)).brightness,
      Brightness.light,
    );

    await tapMenuRow(tester, 'Dark Mode');

    expect(
      Theme.of(tester.element(find.byType(Scaffold).first)).brightness,
      Brightness.dark,
      reason: 'theme should flip to dark',
    );
    expect(prefs.getString(SettingsRepositoryImpl.themeModeKey), 'dark');

    // The switch reads back the state it just set, rather than always showing
    // the same row whichever mode is on.
    await tester.tap(find.byIcon(FlutterRemix.more_2_fill));
    await tester.pumpAndSettle();
    expect(tester.widget<Switch>(find.byType(Switch).first).value, isTrue);
  });
}
