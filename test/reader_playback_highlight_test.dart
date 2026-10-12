// Connects T7's PlaybackStateRepository to the reader: when the currently
// playing ayah changes, the reader turns to its page automatically, with no
// tap or other UI interaction — see QuranReaderScreen._onPlaybackChanged.
//
// Gapped audio means there is nothing to infer here: a currentAyah change
// only ever fires the moment AudioPlaybackService actually starts that
// ayah's own file, so driving playback ayah by ayah (via the same
// FakeAudioPlayerEngine plumbing audio_playback_service_test.dart uses) is
// the automated equivalent of "play three consecutive ayahs and watch the
// highlight follow" — the manual check the task names.

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:quran_app/core/constants/mushaf.dart';
import 'package:quran_app/core/theme/app_theme.dart';
import 'package:quran_app/features/audio/data/audio_download_controller.dart';
import 'package:quran_app/features/audio/data/audio_playback_service.dart';
import 'package:quran_app/features/audio/data/audio_queue.dart';
import 'package:quran_app/features/audio/data/playback_state_repository.dart';
import 'package:quran_app/features/audio/domain/audio_file_naming.dart';
import 'package:quran_app/features/audio/domain/ayah_position.dart';
import 'package:quran_app/features/audio/domain/reciter.dart';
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
import 'package:quran_app/features/settings/domain/settings_repository.dart';
import 'package:quran_app/features/settings/presentation/reading_preferences_provider.dart';
import 'package:quran_app/features/settings/presentation/theme_provider.dart';
import 'package:quran_app/features/tags/domain/tag_repository.dart';
import 'package:quran_app/features/translation/presentation/translation_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'support/build_test_audio_download_controller.dart';
import 'support/fake_audio_player_engine.dart';
import 'support/fake_bookmark_repository.dart';
import 'support/fake_tag_repository.dart';
import 'support/fake_translation_repository.dart';
import 'support/fake_word_note_repository.dart';
import 'support/reader_screen_providers.dart';

const _reciter = Reciter(
  id: 1,
  name: 'Test Reciter',
  baseUrl: 'https://everyayah.com/data/Test_Reciter_128kbps/',
  isGapless: false,
);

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

  late Directory tempDir;
  late FakeAudioPlayerEngine engine;
  late AudioPlaybackService service;
  late PlaybackStateRepository playbackState;

  setUp(() {
    tempDir = Directory.systemTemp.createTempSync('reader_playback_test');
  });

  tearDown(() {
    if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
  });

  void writeAyahFile(int surah, int ayah) {
    File(
      '${tempDir.path}/${AudioFileNaming.fileNameFor(surah, ayah, 'mp3')}',
    ).writeAsBytesSync([1]);
  }

  void writeBismillahFile() {
    File('${tempDir.path}/bismillah.mp3').writeAsBytesSync([1]);
  }

  Future<void> pumpReader(
    WidgetTester tester, {
    required int initialPage,
  }) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();

    final lastSurah = repository.getSurahs().last;
    final queue = AudioQueue(
      _reciter,
      const AyahPosition(1, 1),
      AyahPosition(lastSurah.number, lastSurah.ayahCount),
      quranMetadata: repository,
      audioDirectory: tempDir,
    );
    engine = FakeAudioPlayerEngine();
    service = AudioPlaybackService(queue: queue, engine: engine);
    playbackState = PlaybackStateRepository(service);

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
          ChangeNotifierProvider<MushafPageStore>.value(
            value: MushafPageStore.unavailable(),
          ),
          ChangeNotifierProvider<PlaybackStateRepository>.value(
            value: playbackState,
          ),
          ChangeNotifierProvider<AudioDownloadController>.value(
            value: buildTestAudioDownloadController(
              quranMetadata: repository,
              playback: service,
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
              final readingPrefsRepo = ReadingPreferencesRepositoryImpl(prefs);
              return ReadingPreferencesProvider(
                readingPrefsRepo,
                initialPageType: readingPrefsRepo.getPageType(),
                initialShowPageInfo: readingPrefsRepo.getShowPageInfo(),
                initialDisplayMarkerPopups: readingPrefsRepo
                    .getDisplayMarkerPopups(),
                initialHighlightBookmarks: readingPrefsRepo
                    .getHighlightBookmarks(),
                initialVolumeKeyNavigation: readingPrefsRepo
                    .getVolumeKeyNavigation(),
                initialScrollingMode: readingPrefsRepo.getScrollingMode(),
                initialAutoScrollSpeed: readingPrefsRepo.getAutoScrollSpeed(),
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
  }

  testWidgets('three consecutive ayahs on the same page do not turn the leaf', (
    tester,
  ) async {
    // Al-Fatiha's first three ayahs all sit on page 1.
    final page1 = repository.pageForAyah(1, 1);
    expect(repository.pageForAyah(1, 2), page1);
    expect(repository.pageForAyah(1, 3), page1);

    writeAyahFile(1, 1);
    writeAyahFile(1, 2);
    writeAyahFile(1, 3);
    writeBismillahFile();

    await pumpReader(tester, initialPage: page1);
    expect(find.text('page $page1'), findsOneWidget);

    await service.play(); // ayah 1 (Bismillah first, then the ayah)
    await tester.pump();
    expect(service.currentAyah, 1);
    expect(find.text('page $page1'), findsOneWidget);

    await service.next(); // ayah 2
    await tester.pump();
    expect(service.currentAyah, 2);
    expect(find.text('page $page1'), findsOneWidget);

    await service.next(); // ayah 3
    await tester.pump();
    expect(service.currentAyah, 3);
    expect(find.text('page $page1'), findsOneWidget);
  });

  testWidgets(
    'moving to an ayah on a different Surah/page turns the reader there automatically',
    (tester) async {
      final page1 = repository.pageForAyah(1, 1);
      final surah1AyahCount = repository
          .getSurahs()
          .firstWhere((s) => s.number == 1)
          .ayahCount;
      final surah2Page = repository.pageForAyah(2, 1);
      expect(
        surah2Page,
        isNot(page1),
        reason: 'Surah 2 must open on a different page from Surah 1',
      );

      for (var ayah = 1; ayah <= surah1AyahCount; ayah++) {
        writeAyahFile(1, ayah);
      }
      writeAyahFile(2, 1);
      writeBismillahFile();

      await pumpReader(tester, initialPage: page1);
      await service.play(); // Surah 1, ayah 1
      await tester.pump();
      expect(find.text('page $page1'), findsOneWidget);

      // Sequentially through the rest of Al-Fatiha and across the Surah
      // boundary into Al-Baqarah — a genuine playback transition, not a
      // direct jump, so this exercises the same path real listening does.
      for (var ayah = 2; ayah <= surah1AyahCount; ayah++) {
        await service.next();
        await tester.pump();
      }
      expect(service.currentSurah, 1);
      expect(find.text('page $page1'), findsOneWidget);

      await service.next(); // crosses into Surah 2 -> Bismillah plays first.
      await tester.pump();
      engine.fireCompleted(); // Bismillah finishes -> ayah 1 itself loads.
      // pumpAndSettle, not pump: _onPlaybackChanged starts an animated page
      // turn, and _currentPage only updates once it settles.
      await tester.pumpAndSettle();

      expect(service.currentSurah, 2);
      expect(service.currentAyah, 1);
      expect(find.text('page $surah2Page'), findsOneWidget);
      expect(find.text('page $page1'), findsNothing);
    },
  );

  testWidgets(
    'a single ayah pressed from the toolbar still follows the recitation onto the next page',
    (tester) async {
      // followPage is false for a toolbar preview, but the reader now follows
      // playback across pages regardless while audio is playing — a listener
      // who hears the voice cross onto the next page wants the page with it.
      final page1 = repository.pageForAyah(1, 1);
      final surah1AyahCount = repository
          .getSurahs()
          .firstWhere((s) => s.number == 1)
          .ayahCount;
      final surah2Page = repository.pageForAyah(2, 1);
      expect(surah2Page, isNot(page1));

      for (var ayah = 1; ayah <= surah1AyahCount; ayah++) {
        writeAyahFile(1, ayah);
      }
      writeAyahFile(2, 1);
      writeBismillahFile();

      await pumpReader(tester, initialPage: page1);

      // Play Al-Fatiha's last ayah straight from its own action toolbar.
      await playbackState.playAyah(1, surah1AyahCount);
      await tester.pump();
      expect(playbackState.value.followPage, isFalse);
      expect(find.text('page $page1'), findsOneWidget);

      await service.next(); // crosses into Surah 2 -> Bismillah plays first.
      await tester.pump();
      engine.fireCompleted(); // Bismillah finishes -> Surah 2 ayah 1 loads.
      await tester.pumpAndSettle();

      expect(service.currentSurah, 2);
      expect(service.currentAyah, 1);
      expect(find.text('page $surah2Page'), findsOneWidget);
      expect(find.text('page $page1'), findsNothing);
    },
  );

  testWidgets(
    'rotating mid-recitation snaps the reader back to the ayah being recited',
    (tester) async {
      // A reader who swipes away to glance at another page while listening is
      // given a grace period before playback drags them back — but a rotation
      // is a deliberate re-orientation, and should land straight back on the
      // verse currently being recited.
      final page1 = repository.pageForAyah(1, 1);

      writeAyahFile(1, 1);
      writeAyahFile(1, 2);
      writeAyahFile(1, 3);
      writeBismillahFile();

      await pumpReader(tester, initialPage: page1);
      await service.play(); // Surah 1, ayah 1
      await tester.pump();
      await service.next(); // ayah 2
      await tester.pump();
      await service.next(); // ayah 3 — still on page 1
      await tester.pump();
      expect(find.text('page $page1'), findsOneWidget);

      // Glance ahead by hand, independent of playback (RTL: a positive drag
      // advances a page).
      await tester.drag(find.byType(PageView), const Offset(600, 0));
      await tester.pumpAndSettle();
      expect(find.text('page $page1'), findsNothing);

      // Rotate. No further playback happens — the snap-back is the rotation's
      // own doing, not the next ayah's.
      tester.view.physicalSize = const Size(1800, 2400);
      addTearDown(tester.view.resetPhysicalSize);
      await tester.pumpAndSettle();

      expect(find.text('page $page1'), findsOneWidget);
    },
  );

  testWidgets(
    'a stopped session does not snap the reader back to the last-played page',
    (tester) async {
      final page1 = repository.pageForAyah(1, 1);

      writeAyahFile(1, 1);
      writeBismillahFile();

      await pumpReader(tester, initialPage: page1);
      await service.play(); // Surah 1, ayah 1
      await tester.pump();
      expect(find.text('page $page1'), findsOneWidget);

      // The reader is manually turned away, independently of playback — a
      // positive drag advances to the next page (RTL: see swipeRight in
      // reader_navigation_test.dart).
      await tester.drag(find.byType(PageView), const Offset(600, 0));
      await tester.pumpAndSettle();
      expect(find.text('page $page1'), findsNothing);

      await service.stop();
      await tester.pump();

      // Stopping must not have turned the reader back to Surah 1's page.
      expect(find.text('page $page1'), findsNothing);
    },
  );
}
