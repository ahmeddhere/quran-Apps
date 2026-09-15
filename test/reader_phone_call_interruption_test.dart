// A phone call arriving mid-session must freeze exactly what is on screen —
// recitation audio, Auto Scroll's travel, a running Subac turn — and leave it
// frozen until the reader deliberately resumes it, never on its own the
// moment the call ends. `_QuranReaderScreenState` reacts to this the same way
// it would to any app-backgrounding lifecycle change (a call's own UI takes
// the app out of the foreground on both platforms), which is what
// `tester.binding.handleAppLifecycleStateChanged` simulates here — see
// `keep_screen_awake_test.dart` for the same technique.

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_remix/flutter_remix.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:quran_app/core/constants/mushaf.dart';
import 'package:quran_app/core/theme/app_theme.dart';
import 'package:quran_app/features/audio/data/audio_download_controller.dart';
import 'package:quran_app/features/audio/data/audio_playback_service.dart';
import 'package:quran_app/features/audio/data/playback_state_repository.dart';
import 'package:quran_app/features/audio/data/reciter_selection_controller.dart';
import 'package:quran_app/features/audio/domain/audio_file_naming.dart';
import 'package:quran_app/features/audio/domain/ayah_position.dart';
import 'package:quran_app/features/audio/domain/playback_state.dart';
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
import 'package:quran_app/features/settings/domain/download_amount.dart';
import 'package:quran_app/features/settings/domain/settings_repository.dart';
import 'package:quran_app/features/settings/presentation/reading_preferences_provider.dart';
import 'package:quran_app/features/settings/presentation/theme_provider.dart';
import 'package:quran_app/features/subac/data/subac_controller.dart';
import 'package:quran_app/features/subac/domain/subac_range_resolver.dart';
import 'package:quran_app/features/subac/domain/subac_setup.dart';
import 'package:quran_app/features/tags/domain/tag_repository.dart';
import 'package:quran_app/features/translation/presentation/translation_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'support/build_test_playback_state_repository.dart';
import 'support/fake_audio_download_repository.dart';
import 'support/fake_audio_downloader.dart';
import 'support/fake_bookmark_repository.dart';
import 'support/fake_free_space_provider.dart';
import 'support/fake_reciter_repository.dart';
import 'support/fake_tag_repository.dart';
import 'support/fake_translation_repository.dart';
import 'support/fake_word_note_repository.dart';
import 'support/reader_screen_providers.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Database db;
  late QuranMetadataRepositoryImpl metadataRepository;
  late Directory audioDirectory;

  setUpAll(() async {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    db = await databaseFactory.openDatabase(
      File('assets/quran.db').absolute.path,
      options: OpenDatabaseOptions(readOnly: true),
    );
    metadataRepository = QuranMetadataRepositoryImpl(
      QuranDatabaseDataSource(db),
    );
    await metadataRepository.load();
  });

  tearDownAll(() async => db.close());

  setUp(() {
    audioDirectory = Directory.systemTemp.createTempSync(
      'reader_phone_call_interruption_test',
    );
  });

  tearDown(() async {
    if (!audioDirectory.existsSync()) return;
    for (var attempt = 0; attempt < 5; attempt++) {
      try {
        audioDirectory.deleteSync(recursive: true);
        return;
      } on FileSystemException {
        if (attempt == 4) rethrow;
        await Future<void>.delayed(const Duration(milliseconds: 200));
      }
    }
  });

  Future<(AudioPlaybackService, AudioDownloadController)> pumpReader(
    WidgetTester tester, {
    int initialPage = 1,
  }) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(800, 1000);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final appSettings = AppSettings(prefs);
    await appSettings.setDownloadAmount(DownloadAmount.surahs);
    final playback = buildTestAudioPlaybackService(
      metadataRepository,
      audioDirectory: audioDirectory,
    );
    final playbackState = PlaybackStateRepository(playback);
    final reciterSelection = ReciterSelectionController(
      reciters: const FakeReciterRepository([testReciter]),
      downloads: FakeAudioDownloadRepository(),
      playback: playback,
      appSettings: appSettings,
      quranMetadata: metadataRepository,
      audioRoot: Directory.systemTemp,
    );
    final downloadController = AudioDownloadController(
      playback: playback,
      playbackState: playbackState,
      appSettings: appSettings,
      quranMetadata: metadataRepository,
      downloader: FakeAudioDownloader(),
      freeSpaceProvider: FakeFreeSpaceProvider(1 << 40),
      downloadRegistry: FakeAudioDownloadRepository(),
    );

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
          ...readerScreenProviders(appSettings),
          Provider<TagRepository>.value(value: FakeTagRepository()),
          Provider<WordNoteRepository>.value(value: FakeWordNoteRepository()),
          ChangeNotifierProvider<MushafPageStore>.value(
            value: MushafPageStore.unavailable(),
          ),
          ChangeNotifierProvider<PlaybackStateRepository>.value(
            value: playbackState,
          ),
          ChangeNotifierProvider<AudioDownloadController>.value(
            value: downloadController,
          ),
          Provider<ReciterSelectionController>.value(value: reciterSelection),
          Provider<AppSettings>.value(value: appSettings),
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
              );
            },
          ),
        ],
        child: Consumer<ThemeProvider>(
          builder: (context, theme, _) => MaterialApp(
            themeMode: theme.themeMode,
            theme: AppTheme.light,
            darkTheme: AppTheme.dark,
            home: QuranReaderScreen(initialPage: initialPage),
          ),
        ),
      ),
    );
    await tester.pump();
    return (playback, downloadController);
  }

  Future<void> setLifecycle(
    WidgetTester tester,
    AppLifecycleState state,
  ) async {
    tester.binding.handleAppLifecycleStateChanged(state);
    await tester.pump();
  }

  double offset(WidgetTester tester) => tester
      .state<ScrollableState>(find.byType(Scrollable).first)
      .position
      .pixels;

  /// Long enough for the menu sheet to open or close and its rows to finish
  /// staggering in. Fixed pumps rather than `pumpAndSettle`: a running Auto
  /// Scroll session drives a ticker that never settles.
  const sheetTransition = Duration(milliseconds: 500);

  Finder menuRow(String label) => find.descendant(
    of: find.byType(BottomSheet),
    matching: find.textContaining(label),
  );

  /// The reader's one Auto Scroll control. It used to be an icon in the top
  /// bar; it is a switch row in the index menu now, which both starts and
  /// ends a session exactly as the icon did.
  Future<void> tapAutoScrollButton(WidgetTester tester) async {
    await tester.tap(find.byTooltip('Index and menu'));
    await tester.pump();
    await tester.pump(sheetTransition);
    final row = menuRow('Auto Scroll');
    await tester.ensureVisible(row);
    await tester.pump();
    await tester.tap(row);
    await tester.pump();
    await tester.pump(sheetTransition);
    await tester.pump(const Duration(milliseconds: 300));
  }

  List<({int surah, int ayah})> expandRange(
    AyahPosition start,
    AyahPosition end,
  ) {
    final out = <({int surah, int ayah})>[];
    for (final surah in metadataRepository.getSurahs()) {
      if (surah.number < start.surah || surah.number > end.surah) continue;
      final first = surah.number == start.surah ? start.ayah : 1;
      final last = surah.number == end.surah ? end.ayah : surah.ayahCount;
      for (var ayah = first; ayah <= last; ayah++) {
        out.add((surah: surah.number, ayah: ayah));
      }
    }
    return out;
  }

  /// Taps the Subac icon and returns the reader's [SubacController] once the
  /// session is running, with the range's audio (and the shared Bismillah
  /// opener) pre-written so the tap's download resolves with no real disk
  /// I/O.
  Future<SubacController> startSubacFromIcon(
    WidgetTester tester,
    SubacRangeBounds bounds,
  ) async {
    for (final pos in expandRange(bounds.start, bounds.end)) {
      File(
        '${audioDirectory.path}/'
        '${AudioFileNaming.fileNameFor(pos.surah, pos.ayah, 'mp3')}',
      ).writeAsBytesSync([1]);
    }
    File('${audioDirectory.path}/bismillah.mp3').writeAsBytesSync([1]);

    // Subac is reached from the reader's hamburger menu now: the hamburger
    // opens the Index sheet, whose "More options" button opens the same
    // options sheet the old bottom nav's Memorize destination used to.
    await tester.tap(find.byTooltip('Index and menu'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('More options'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Memorize').last);
    await tester.runAsync(() async {
      await Future<void>.delayed(const Duration(milliseconds: 200));
    });
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    // Any widget under the reader's own subtree reaches the same
    // `SubacController` — the top bar sits in the same `build()` as the
    // since-removed bottom nav this used to read off, below where the
    // provider is registered.
    return Provider.of<SubacController>(
      tester.element(find.byType(ReaderTopBar)),
      listen: false,
    );
  }

  // ---- plain recitation playback -----------------------------------------

  testWidgets(
    'an incoming call pauses recitation playback and does not resume once '
    'the call ends',
    (tester) async {
      final (playback, _) = await pumpReader(tester);
      // Al-Fatihah's own 7 ayahs, matching how the reciter-bar Play tests set
      // this up — a real (if empty) file is all `AudioQueue.getAudioPath`
      // needs to consider the ayah downloaded.
      for (var ayah = 1; ayah <= 7; ayah++) {
        File(
          '${audioDirectory.path}/${AudioFileNaming.fileNameFor(1, ayah, 'mp3')}',
        ).writeAsBytesSync([1]);
      }

      await tester.tap(find.byIcon(FlutterRemix.play_fill));
      await tester.pumpAndSettle();
      expect(playback.state, PlaybackState.playing);

      await setLifecycle(tester, AppLifecycleState.inactive);
      expect(playback.state, PlaybackState.paused);

      // The call ends — nothing here ever asks it to resume on its own.
      await setLifecycle(tester, AppLifecycleState.resumed);
      expect(playback.state, PlaybackState.paused);
    },
  );

  // ---- Subac ---------------------------------------------------------------

  testWidgets(
    'an incoming call pauses a running Subac session exactly where it '
    'stands, and does not resume it once the call ends',
    (tester) async {
      final bounds = SubacRangeResolver(
        metadataRepository,
      ).forStart(SubacRangeMode.page, SubacStartFrom.currentPage, 1)!;
      await pumpReader(tester);

      final subac = await startSubacFromIcon(tester, bounds);
      expect(subac.isActive, isTrue);
      expect(subac.isPaused, isFalse);
      final ayahBeforeCall = subac.currentAyah;

      await setLifecycle(tester, AppLifecycleState.inactive);
      expect(subac.isPaused, isTrue);
      // Exactly where it stood — no ayah skipped or lost by the freeze.
      expect(subac.currentAyah, ayahBeforeCall);

      await setLifecycle(tester, AppLifecycleState.resumed);
      expect(subac.isPaused, isTrue);
    },
  );

  // ---- Auto Scroll -----------------------------------------------------

  testWidgets(
    'an incoming call freezes Auto Scroll travel exactly where it stands, '
    'and does not resume it once the call ends',
    (tester) async {
      await pumpReader(tester, initialPage: 10);
      await tapAutoScrollButton(tester);

      final started = offset(tester);
      await tester.pump(const Duration(seconds: 2));
      expect(
        offset(tester),
        greaterThan(started),
        reason: 'Auto Scroll should already be travelling',
      );

      await setLifecycle(tester, AppLifecycleState.inactive);
      final held = offset(tester);
      await tester.pump(const Duration(seconds: 2));
      expect(offset(tester), held);

      // The call ends — the ticker stays stopped until the reader taps the
      // page themselves.
      await setLifecycle(tester, AppLifecycleState.resumed);
      await tester.pump(const Duration(seconds: 2));
      expect(offset(tester), held);
    },
  );
}
