import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/constants/mushaf.dart';
import '../core/database/app_database.dart';
import '../core/database/hadith_database.dart';
import '../core/database/quran_database.dart';
import '../features/activity/data/activity_repository_impl.dart';
import '../features/activity/domain/activity_repository.dart';
import '../features/adkar/data/adkar_database_data_source.dart';
import '../features/adkar/data/adkar_repository_impl.dart';
import '../features/adkar/data/adkar_table.dart';
import '../features/adkar/domain/adkar.dart';
import '../features/adkar/domain/adkar_repository.dart';
import '../features/audio/data/audio_catalog.dart';
import '../features/audio/data/audio_catalog_sync.dart';
import '../features/audio/data/audio_download_controller.dart';
import '../features/audio/data/audio_download_database_data_source.dart';
import '../features/audio/data/audio_download_repository_impl.dart';
import '../features/audio/data/audio_download_table.dart';
import '../features/audio/data/audio_manager_controller.dart';
import '../features/audio/data/audio_playback_service.dart';
import '../features/audio/data/audio_queue.dart';
import '../features/audio/data/device_free_space_provider.dart';
import '../features/audio/data/gapless_reciters.dart';
import '../features/audio/data/http_audio_downloader.dart';
import '../features/audio/data/just_audio_player_engine.dart';
import '../features/audio/data/per_ayah_tafsir_reciters.dart';
import '../features/audio/data/playback_state_repository.dart';
import '../features/audio/data/quran_app_timing_database.dart';
import '../features/audio/data/recitation_timing_database_data_source.dart';
import '../features/audio/data/recitation_timing_sync.dart';
import '../features/audio/data/recitation_timing_table.dart';
import '../features/audio/data/recitation_timings.dart';
import '../features/audio/data/reciter_audio_directory.dart';
import '../features/audio/data/reciter_download_manager.dart';
import '../features/audio/data/reciter_repository_impl.dart';
import '../features/audio/data/reciter_selection_controller.dart';
import '../features/audio/data/tafsir_audio_store.dart';
import '../features/audio/data/tafsir_download_manager.dart';
import '../features/audio/data/tafsir_playback_controller.dart';
import '../features/audio/data/tafsir_set_sync.dart';
import '../features/audio/data/tafsir_timing_database_data_source.dart';
import '../features/audio/data/tafsir_timing_sync.dart';
import '../features/audio/data/tafsir_timing_table.dart';
import '../features/audio/data/timed_tafsir_reciters.dart';
import '../features/audio/data/timing_files.dart';
import '../features/audio/domain/audio_download_repository.dart';
import '../features/audio/domain/audio_downloader.dart';
import '../features/audio/domain/ayah_position.dart';
import '../features/audio/domain/free_space_provider.dart';
import '../features/audio/domain/reciter_repository.dart';
import '../features/audio/domain/tafsir_reciter.dart';
import '../features/backup/data/quran_backup_service.dart';
import '../features/bookmarks/data/bookmark_database_data_source.dart';
import '../features/bookmarks/data/bookmark_repository_impl.dart';
import '../features/bookmarks/data/bookmark_table.dart';
import '../features/bookmarks/data/bookmark_tag_table.dart';
import '../features/bookmarks/data/legacy_bookmark_store.dart';
import '../features/bookmarks/domain/bookmark.dart';
import '../features/bookmarks/domain/bookmark_repository.dart';
import '../features/hadith/data/hadith_audio_controller.dart';
import '../features/hadith/data/hadith_bookmark_repository_impl.dart';
import '../features/hadith/data/hadith_bookmark_table.dart';
import '../features/hadith/data/hadith_database_data_source.dart';
import '../features/hadith/data/hadith_note_database_data_source.dart';
import '../features/hadith/data/hadith_note_repository_impl.dart';
import '../features/hadith/data/hadith_note_table.dart';
import '../features/hadith/data/hadith_progress_repository_impl.dart';
import '../features/hadith/data/hadith_repository_impl.dart';
import '../features/hadith/data/hadith_search_history.dart';
import '../features/hadith/data/hadith_search_index.dart';
import '../features/hadith/data/hadith_tafsir_timings.dart';
import '../features/hadith/data/hadith_user_data_reconciler.dart';
import '../features/hadith/domain/hadith.dart';
import '../features/hadith/domain/hadith_baab.dart';
import '../features/hadith/domain/hadith_book.dart';
import '../features/hadith/domain/hadith_bookmark_repository.dart';
import '../features/hadith/domain/hadith_chapter.dart';
import '../features/hadith/domain/hadith_grade_record.dart';
import '../features/hadith/domain/hadith_markup.dart';
import '../features/hadith/domain/hadith_note.dart';
import '../features/hadith/domain/hadith_note_repository.dart';
import '../features/hadith/domain/hadith_progress_repository.dart';
import '../features/hadith/domain/hadith_reading_position.dart';
import '../features/hadith/domain/hadith_repository.dart';
import '../features/hadith/domain/hadith_scholarly.dart';
import '../features/hijri_calendar/data/calendar_note_repository_impl.dart';
import '../features/hijri_calendar/domain/calendar_note_repository.dart';
import '../features/notes/data/word_note_database_data_source.dart';
import '../features/notes/data/word_note_repository_impl.dart';
import '../features/notes/data/word_note_table.dart';
import '../features/notes/domain/word_note_repository.dart';
import '../features/quran/data/mushaf_download_controller.dart';
import '../features/quran/data/mushaf_edition_downloader.dart';
import '../features/quran/data/mushaf_page_store.dart';
import '../features/quran/data/mushaf_width.dart';
import '../features/quran/data/quran_database_data_source.dart';
import '../features/quran/data/quran_image_client.dart';
import '../features/quran/data/quran_image_config.dart';
import '../features/quran/data/quran_metadata_repository_impl.dart';
import '../features/quran/domain/quran_metadata_repository.dart';
import '../features/quran/presentation/widgets/quran_page_metadata.dart';
import '../features/reading_progress/data/last_page_table.dart';
import '../features/reading_progress/data/reading_progress_repository_impl.dart';
import '../features/reading_progress/data/recent_pages_store.dart';
import '../features/reading_progress/domain/reading_progress_repository.dart';
import '../features/sessions/data/reading_session_database_data_source.dart';
import '../features/sessions/data/reading_session_repository_impl.dart';
import '../features/sessions/data/reading_session_table.dart';
import '../features/sessions/domain/reading_session.dart';
import '../features/sessions/domain/reading_session_repository.dart';
import '../features/settings/data/app_settings.dart';
import '../features/settings/data/reading_preferences_repository_impl.dart';
import '../features/settings/data/settings_repository_impl.dart';
import '../features/settings/domain/app_language.dart';
import '../features/settings/domain/mushaf_page_type.dart';
import '../features/settings/domain/reading_preferences_repository.dart';
import '../features/settings/domain/settings_repository.dart';
import '../features/tags/data/ayah_tag_table.dart';
import '../features/tags/data/hadith_tag_database_data_source.dart';
import '../features/tags/data/hadith_tag_repository_impl.dart';
import '../features/tags/data/hadith_tag_table.dart';
import '../features/tags/data/tag_database_data_source.dart';
import '../features/tags/data/tag_repository_impl.dart';
import '../features/tags/data/tag_table.dart';
import '../features/tags/domain/hadith_tag_repository.dart';
import '../features/tags/domain/tag.dart';
import '../features/tags/domain/tag_repository.dart';
import '../features/tasbih/data/tasbih_repository_impl.dart';
import '../features/tasbih/domain/tasbih_repository.dart';
import '../features/translation/data/bundled_somali_translation.dart';
import '../features/translation/data/quranenc_api.dart';
import '../features/translation/data/somali_translation_repository.dart';
import '../features/translation/data/translation_cache_data_source.dart';
import '../features/translation/data/translation_cache_table.dart';
import '../features/translation/data/translation_repository_impl.dart';
import '../features/translation/domain/reader_content_mode.dart';
import '../features/translation/domain/translated_ayah.dart';
import '../features/translation/domain/translation_edition.dart';
import '../features/translation/domain/translation_repository.dart';

/// Everything the widget tree needs, wired up and already hydrated.
///
/// Reading the stored state here rather than in the widgets means the first
/// frame is already correct — no spinners, no post-frame loads, and no flash of
/// the wrong theme.
class AppDependencies {
  final QuranMetadataRepository quranMetadata;

  /// Advanced Options' export / import. Null in a test that supplied none.
  final QuranBackupService? backup;

  /// Renders Mushaf pages and keeps what it renders — the app ships none.
  final MushafPageStore pages;

  /// Downloads and caches all 604 pages on the first run, and reports progress
  /// while it does — see [MushafDownloadController]. `QuranApp` shows the
  /// loading screen until this is complete.
  final MushafDownloadController mushafDownload;

  /// Downloads the Madani 1441 Mushaf when the reader picks it on the Page
  /// Type screen — see [MushafEditionDownloader].
  final MushafEditionDownloader mushafEdition;
  final BookmarkRepository bookmarks;
  final TagRepository tags;
  final ReadingSessionRepository readingSessions;

  /// The reader's short per-word interlinear notes — see `WordNotesLayer`.
  final WordNoteRepository wordNotes;

  /// The reader's private notes on hadiths — see the Hadith detail
  /// screen's "ملاحظات" tab.
  final HadithNoteRepository hadithNotes;

  /// The reader's hadith-tag links — see the Hadith long-press menu's Tag
  /// action and `HadithTagPickerSheet`.
  final HadithTagRepository hadithTags;
  final HadithBookmarkRepository hadithBookmarks;

  /// Recent Hadith searches, kept in `SharedPreferences`.
  final HadithSearchHistory hadithSearchHistory;
  final ReadingProgressRepository readingProgress;

  /// What the reader has done, day by day — the Library's Activity Report.
  final ActivityRepository activity;
  final SettingsRepository settings;

  /// The Tasbih (dhikr counter) tool's progress, presets and preferences —
  /// see `TasbihScreen`.
  final TasbihRepository tasbih;

  /// The Hijri Calendar tool's personal per-day notes — see
  /// `HijriCalendarScreen`.
  final CalendarNoteRepository calendarNotes;

  /// The Adkar (Hisnul Muslim) tool's favorites and per-dua tap-counter
  /// progress — see `AdkarProvider`.
  final AdkarRepository adkar;

  /// The Adkar catalog, parsed from the bundled asset once at startup —
  /// read here rather than lazily so the categories screen opens with real
  /// data on its first frame.
  final List<AdkarCategory> initialAdkarCategories;

  /// The Nine Books' chapters/hadiths, read from `assets/hadith.db` — see
  /// `HadithDatabase`.
  final HadithRepository hadith;

  /// The Nine Books themselves, read once at startup — same reasoning as
  /// [initialAdkarCategories]: the Hadith home screen opens with real data
  /// on its first frame rather than a loading spinner for nine rows.
  final List<HadithBook> initialHadithBooks;

  /// Where the last hadith read is kept — the Hadith feature's counterpart
  /// to [readingProgress]. See `HadithProgressRepository`.
  final HadithProgressRepository hadithProgress;

  /// That position as it stood at launch, read here rather than lazily for
  /// the same reason as [lastReadPage]: opening a chapter has to know
  /// immediately whether to restore, not one frame later.
  ///
  /// Null on a device that has never read a hadith.
  final HadithReadingPosition? lastHadithPosition;

  /// Audio download/playback preferences (streaming, download amount, last
  /// reciter) — see [AppSettings].
  final AppSettings appSettings;

  /// The reader's own display preferences (page type, page info overlay,
  /// marker popups, bookmark highlighting, volume-key navigation).
  final ReadingPreferencesRepository readingPreferences;

  /// Drives the EveryAyah gapped-audio session — the mini player's controls
  /// (play/pause/next/previous/speed/reciter) call this directly. Wired up
  /// from app startup regardless of whether anything is actually playing
  /// yet, the same as [pages] and every other store here.
  final AudioPlaybackService playback;

  /// Publishes [playback]'s state as a UI-facing [PlaybackStateRepository]
  /// — what the reader's ayah highlight watches, so it does not have to
  /// depend on [playback] (and, through it, the audio player implementation)
  /// directly.
  final PlaybackStateRepository playbackState;

  /// Fetches EveryAyah/data audio bytes over the network — what
  /// `GappedDownloadStrategy` uses when a reciter's audio still needs
  /// downloading.
  final AudioDownloader audioDownloader;

  /// Reports free disk space — what `StorageChecker` uses before a download
  /// starts, so an undersized device gets a clear error instead of a
  /// download that starts and stalls partway through.
  final FreeSpaceProvider freeSpaceProvider;

  /// Logs which reciter/file pairs `GappedDownloadStrategy` has confirmed
  /// are actually on disk — a queryable record alongside the files
  /// themselves, kept in the same user database as bookmarks and tags.
  final AudioDownloadRepository audioDownloadRepository;

  /// What the reciter picker calls to switch [playback] onto a newly chosen
  /// reciter — see [ReciterSelectionController].
  final ReciterSelectionController reciterSelection;

  /// What the reader bar's Play button and the ayah action toolbar's Play
  /// button both call — downloads whatever is missing at the current
  /// position before handing off to [playback] — see
  /// [AudioDownloadController].
  final AudioDownloadController audioDownloadController;

  /// What the Audio Manager screens read the reciter catalog from, and call
  /// to download or delete a reciter's audio, Surah by Surah or all at once
  /// — see [AudioManagerController].
  final AudioManagerController audioManager;

  /// The Audio Manager's Surah and whole-reciter downloads, queued and run
  /// for the life of the app so they survive leaving the screen — see
  /// [ReciterDownloadManager].
  final ReciterDownloadManager reciterDownloads;

  /// What the ayah action sheet's Tafsiir button calls — see
  /// [TafsirPlaybackController]. Null for a widget test that supplied no user
  /// database, since the timings the whole feature reads live in one; the
  /// action then reports tafsir as unavailable rather than crashing.
  final TafsirPlaybackController? tafsirPlayback;

  /// What the Tafsiir downloads screen reads and calls to fetch or delete the
  /// tafsir audio in bulk, one per timed sheikh — see [TafsirDownloadManager].
  /// Empty when [tafsirPlayback] is null, for the same reason.
  final List<TafsirDownloadManager> tafsirDownloads;

  /// What the Hadith reader's audio bar plays a hadith's recording through —
  /// see [HadithAudioController]. Null for a widget test that supplied none;
  /// the reader then shows no audio controls.
  final HadithAudioController? hadithAudio;

  /// State read at startup, used to seed the providers.
  final List<Bookmark> initialBookmarks;
  final List<Tag> initialTags;
  final List<ReadingSession> initialReadingSessions;

  /// Where this device left off, or null if it has never read a page — which
  /// is what decides whether the app opens on the index or on the Mushaf.
  final int? lastReadPage;

  final AppThemeMode initialThemeMode;

  /// The interface language chosen under Settings, or null to follow the
  /// device's.
  final AppLanguage? initialLanguage;

  /// The translation edition chosen in translation settings, or null if none
  /// has been chosen yet.
  final String? initialTranslationKey;

  /// Whether the reader last showed the Mushaf or the translation view.
  final ReaderContentMode initialReaderMode;

  /// Loads the QuranEnc translation list and per-surah text, cached on device.
  final TranslationRepository translationRepository;

  const AppDependencies({
    required this.quranMetadata,
    required this.pages,
    required this.mushafDownload,
    required this.mushafEdition,
    required this.bookmarks,
    required this.tags,
    required this.readingSessions,
    required this.wordNotes,
    required this.hadithNotes,
    required this.hadithTags,
    required this.hadithBookmarks,
    required this.hadithSearchHistory,
    required this.readingProgress,
    required this.activity,
    required this.settings,
    required this.tasbih,
    required this.calendarNotes,
    required this.adkar,
    required this.initialAdkarCategories,
    required this.hadith,
    required this.initialHadithBooks,
    required this.hadithProgress,
    required this.lastHadithPosition,
    required this.appSettings,
    required this.readingPreferences,
    required this.playback,
    required this.playbackState,
    required this.audioDownloader,
    required this.freeSpaceProvider,
    required this.audioDownloadRepository,
    required this.reciterSelection,
    required this.audioDownloadController,
    required this.audioManager,
    required this.reciterDownloads,
    this.tafsirPlayback,
    this.tafsirDownloads = const [],
    this.hadithAudio,
    this.backup,
    required this.initialBookmarks,
    required this.initialTags,
    required this.initialReadingSessions,
    required this.lastReadPage,
    required this.initialThemeMode,
    this.initialLanguage,
    required this.initialTranslationKey,
    required this.initialReaderMode,
    required this.translationRepository,
  });

  /// Opens the local stores, builds every repository and reads the startup
  /// state. Call once, before `runApp`.
  ///
  /// Three stores are opened, and they are not interchangeable: the bundled
  /// Quran index is read-only and replaced wholesale by a shipped update,
  /// [AppDatabase] holds what the user has saved and is migrated in place, and
  /// [MushafPageStore] holds pages this device has rendered, which are a cache
  /// and may be thrown away at any time.
  static Future<AppDependencies> bootstrap() async {
    // Started together rather than awaited one at a time: none of the three
    // depends on another, so there is no reason the on-disk Quran asset copy
    // and the user database's migrations should wait on `SharedPreferences`
    // (or each other) to even begin.
    final prefsFuture = SharedPreferences.getInstance();
    final databaseFuture = QuranDatabase.instance();
    final hadithDatabaseFuture = HadithDatabase.instance();
    // Needed later for the audio queue's directory, but not for anything
    // above it — started here so it overlaps with everything else instead of
    // adding its own wait at the point it's actually used.
    final supportDirFuture = getApplicationSupportDirectory();
    final userDatabaseFuture = AppDatabase.instance(
      migrations: [
        ...BookmarkTable.migrations,
        ...TagTable.migrations,
        ...AyahTagTable.migrations,
        // After bookmarks and tags: it references both.
        ...BookmarkTagTable.migrations,
        ...LastPageTable.migrations,
        ...AudioDownloadTable.migrations,
        ...WordNoteTable.migrations,
        ...TranslationCacheTable.migrations,
        ...ReadingSessionTable.migrations,
        ...AdkarTable.migrations,
        ...HadithNoteTable.migrations,
        ...HadithTagTable.migrations,
        ...HadithBookmarkTable.migrations,
        // Parent before child: `tafsir_timings` references `tafsir_reciters`.
        // SQLite resolves a foreign key's target lazily, so the reverse order
        // would also create cleanly — this keeps the two readable together.
        ...TafsirReciterTable.migrations,
        ...TafsirTimingTable.migrations,
        ...RecitationTimingTable.migrations,
      ],
    );
    final prefs = await prefsFuture;
    final database = await databaseFuture;
    final userDatabase = await userDatabaseFuture;
    final hadithDatabase = await hadithDatabaseFuture;

    final adkar = AdkarRepositoryImpl(
      prefs,
      AdkarDatabaseDataSource(userDatabase),
    );
    // Started here so the first-run seed (or, after that, the plain table
    // read) overlaps with everything below that doesn't depend on it,
    // rather than adding its own wait at the end.
    final adkarCategoriesFuture = adkar.loadCategories();

    // Hadith search reads an index the phone builds once from the bundled
    // text (the APK leaves it out). Built a few seconds after launch, off
    // the start-up path, so a first search usually finds it ready.
    final hadithSource = HadithDatabaseDataSource(
      hadithDatabase,
      searchIndex: HadithSearchIndex(
        hadithDatabase,
        directory: p.dirname(hadithDatabase.path),
      ),
    );
    Future<void>.delayed(
      const Duration(seconds: 5),
      hadithSource.warmSearch,
    ).ignore();
    final hadith = HadithRepositoryImpl(hadithSource);
    // Same reasoning as adkarCategoriesFuture above.
    final hadithBooksFuture = hadith.getBooks();

    final appSettings = AppSettings(prefs);

    // The session every screen finds in place from launch: whichever
    // reciter this device last selected (see [AppSettings.setLastReciterKey]),
    // or the catalog's first entry on a device that has never chosen one —
    // never the first entry overriding a real choice.
    //
    // Gapless reciters are only in the catalog once they have timings, so
    // who has them is read first — a device whose last reciter was one of
    // them must find it there, not fall back to the first entry. Of the
    // timings themselves, only that reciter's are read before the app opens;
    // the rest follow below, see [RecitationTimings]. Started here so it
    // overlaps with everything up to where its result is needed.
    final supportDir = await supportDirFuture;
    // Every reciter, Tafsiir Sheikh and hadith book list reads the audio
    // catalog, so it is set before any of them is read: the copy the server
    // last published, held on this phone, or the lists this build ships with.
    // A newer one is fetched after launch (below) and used from the next.
    // The timings and the audio catalog, as plain files on the server. One
    // instance, so every sync at a launch shares one manifest request.
    final timingFiles = TimingFiles();
    final audioCatalog = AudioCatalogSync(
      file: File(p.join(supportDir.path, 'audio_catalog.json')),
      server: timingFiles,
    );
    AudioCatalog.current = await audioCatalog.load();
    if (AudioCatalog.current.skipped.isNotEmpty) {
      debugPrint('AudioCatalog: left out ${AudioCatalog.current.skipped}');
    }
    final audioRoot = Directory(p.join(supportDir.path, 'audio'));
    final recitationTimingSource = RecitationTimingDatabaseDataSource(
      userDatabase,
    );
    final recitationTimings = RecitationTimings(
      recitationTimingSource,
      localDatabases: ({reciterId}) => QuranAppTimingDatabase.readAll(
        audioRoot,
        GaplessReciters.all.where(
          (r) => reciterId == null || r.id == reciterId,
        ),
      ),
      localReciterIds: () => {
        for (final reciter in GaplessReciters.all)
          if (QuranAppTimingDatabase.isDownloaded(audioRoot, reciter))
            reciter.id,
      },
    );
    final reciters = ReciterRepositoryImpl(timings: recitationTimings);
    final defaultReciterFuture = () async {
      try {
        await recitationTimings.loadReciterIds();
        final reciter = reciters.resolveActiveReciter(
          appSettings.getLastReciterKey(),
        );
        if (reciter.isGapless) await recitationTimings.loadReciter(reciter.id);
      } on Object catch (error) {
        debugPrint('RecitationTimings: none loaded ($error)');
      }
      return reciters.resolveActiveReciter(appSettings.getLastReciterKey());
    }();

    final quranMetadata = QuranMetadataRepositoryImpl(
      QuranDatabaseDataSource(database),
    );
    // Started before being awaited, alongside the metadata load below: opening
    // the on-disk page cache is local I/O with nothing to wait on from
    // the database read happening in parallel. There is no network call here
    // at all — see [MushafPageStore.open].
    final pagesFuture = MushafPageStore.open(
      client: QuranImageClient(baseUrl: QuranImageConfig.dev.baseUrl),
      pageRatio: _readingWindowPageRatio(),
    );
    // Whether every page file is there decides if the app opens on the
    // reader or the download screen; counted off this thread, meanwhile.
    // Null — the controller then looks itself — if that fails.
    final pagesWholeFuture = pagesFuture
        .then<bool?>((store) => store.cache?.checkEveryLineFile())
        .catchError((Object _) => null);
    // Hydrate the page/Surah/Juz' cache up front so the reader can look pages
    // up synchronously while swiping.
    await quranMetadata.load();
    final pages = await pagesFuture;

    final bookmarks = BookmarkRepositoryImpl(
      BookmarkDatabaseDataSource(userDatabase),
    );
    // One-off, for readers upgrading from the build that kept bookmarks in
    // preferences. It resolves the Surah/Ayah/Juz' each saved page carries,
    // which is why it has to run after the metadata cache is loaded.
    await bookmarks.importLegacyBookmarks(
      legacy: LegacyBookmarkStore(prefs),
      metadata: quranMetadata,
    );

    final tags = TagRepositoryImpl(TagDatabaseDataSource(userDatabase));

    final readingProgress = ReadingProgressRepositoryImpl(
      prefs,
      recentPages: RecentPagesStore(userDatabase),
    );
    final hadithProgress = HadithProgressRepositoryImpl(prefs);
    // Before anything reads them: keep notes, tags, sessions and the last
    // position on the right hadith even if the bundled database's row ids
    // moved — see [HadithUserDataReconciler]. Never fatal: a failure leaves
    // every row exactly as it was.
    try {
      final report = await HadithUserDataReconciler(
        userDb: userDatabase,
        hadith: hadith,
        progress: hadithProgress,
      ).run();
      debugPrint('Hadith user data: $report');
    } catch (error) {
      debugPrint('Hadith user data reconcile failed ($error)');
    }
    final readingPreferences = ReadingPreferencesRepositoryImpl(prefs);
    // The Mushaf the reader last chose. One that is not whole on this device
    // (cleared storage, a download that never finished) falls back to the
    // classic set every install has, so the reader always has pages.
    final savedPageType = readingPreferences.getPageType();
    if (savedPageType != MushafPageType.classic &&
        !await pages.usePageType(savedPageType)) {
      await readingPreferences.setPageType(MushafPageType.classic);
    }
    // The page the reader opens on, decoded while the rest of this goes on,
    // so the app's first frame has it instead of a blank sheet.
    final firstPageFuture = _decodeFirstPage(
      pages,
      page: await readingProgress.getLastReadPage() ?? Mushaf.firstPage,
    );
    final readingSessions = ReadingSessionRepositoryImpl(
      ReadingSessionDatabaseDataSource(userDatabase),
    );
    // A device that has never created a session still needs one active
    // session for the reader to track position against — see the Sessions
    // screen's empty state.
    await _ensureDefaultReadingSession(
      readingSessions: readingSessions,
      readingProgress: readingProgress,
      readingPreferences: readingPreferences,
      quranMetadata: quranMetadata,
    );

    final wordNotes = WordNoteRepositoryImpl(
      WordNoteDatabaseDataSource(userDatabase),
    );

    final hadithNotes = HadithNoteRepositoryImpl(
      HadithNoteDatabaseDataSource(userDatabase),
    );

    final hadithTags = HadithTagRepositoryImpl(
      HadithTagDatabaseDataSource(userDatabase),
    );

    final audioDownloadRepository = AudioDownloadRepositoryImpl(
      AudioDownloadDatabaseDataSource(userDatabase),
    );

    final defaultReciter = await defaultReciterFuture;
    final lastSurah = quranMetadata.getSurahs().last;
    // Beside the recitation audio under the same support directory, not
    // inside it: `ReciterSelectionController` resolves every reciter's folder
    // from [audioRoot] by id, and tafsir files are not one reciter's per-ayah
    // clips.
    final tafsirStore = TafsirAudioStore(
      directory: Directory(p.join(supportDir.path, 'tafsir')),
    );
    // Each in a folder of his own, outside `tafsir/`, which the prune below
    // clears of every file Sheekh Abdiqani's timings do not name.
    final timedTafsirStores = {
      for (final sheikh in TimedTafsirReciters.all)
        sheikh.reciter.id: TafsirAudioStore(
          directory: Directory(
            p.join(supportDir.path, 'tafsir_timed', sheikh.folder),
          ),
          config: sheikh.audioConfig,
        ),
    };
    // Everything the first screen does not need waits for it to be up: each
    // of these reads or hashes thousands of rows, or asks the server.
    Future<void>.delayed(
      const Duration(seconds: 1),
      recitationTimings.reload,
    ).catchError((Object error) {
      debugPrint('RecitationTimings: not all loaded ($error)');
    }).ignore();
    final afterLaunch = Future<void>.delayed(const Duration(seconds: 3));
    // Frees downloads the current timings no longer point into — the first
    // timing set's files, renamed on the server, ~55 MB each. Not awaited:
    // nothing at startup reads that folder, and a failure only leaves a file.
    //
    // Before that, picks up any timing set published on the server since the
    // last launch (see [TafsirTimingSync]) — the bundled seed migrations are
    // only the offline fallback. Playback reads the table on every lookup, so
    // new timings apply the moment this lands, with no restart.
    final tafsirTimings = TafsirTimingDatabaseDataSource(userDatabase);
    unawaited(
      afterLaunch
          .then(
            (_) => TafsirTimingSync(
              server: timingFiles,
              timings: tafsirTimings,
            ).sync(),
          )
          .then((updated) {
            if (updated.isNotEmpty) {
              debugPrint('TafsirTimingSync: updated reciter(s) $updated');
            }
          })
          .catchError((Object error) {
            debugPrint('TafsirTimingSync: kept current timings ($error)');
          })
          .then(
            (_) => tafsirTimings.fileNamesForReciter(
              TafsirReciterTable.abdiqaniCayniId,
            ),
          )
          .then(tafsirStore.pruneExcept)
          .then((removed) {
            if (removed > 0) {
              debugPrint('TafsirAudioStore: removed $removed stale file(s)');
            }
          })
          .catchError((Object error) {
            debugPrint('TafsirAudioStore: prune failed ($error)');
          }),
    );
    // The sheikhs recorded in lessons: on offer once their timings are here.
    unawaited(
      afterLaunch
          .then(
            (_) => TafsirSetSync(
              server: timingFiles,
              timings: tafsirTimings,
            ).sync(),
          )
          .then((updated) {
            if (updated.isNotEmpty) {
              debugPrint('TafsirSetSync: updated sheikh(s) $updated');
            }
          })
          .catchError((Object error) {
            debugPrint('TafsirSetSync: kept current timings ($error)');
          }),
    );
    // The gapless reciters' timings, from the same signed service as the
    // tafsir ones. A reciter whose timings land here appears in the pickers
    // the next time they are opened; one already playing keeps the timings
    // it started with until the reload below swaps them in.
    unawaited(
      afterLaunch
          .then(
            (_) => RecitationTimingSync(
              server: timingFiles,
              timings: recitationTimingSource,
            ).sync(),
          )
          .then((updated) async {
            if (updated.isEmpty) return;
            await recitationTimings.reload();
            debugPrint('RecitationTimingSync: updated reciter(s) $updated');
          })
          .catchError((Object error) {
            debugPrint('RecitationTimingSync: kept current timings ($error)');
          }),
    );
    // A reciter, Sheikh or hadith book added on the server: saved now, on
    // offer from the next launch.
    unawaited(
      afterLaunch
          .then((_) => audioCatalog.sync())
          .then((updated) {
            if (updated) debugPrint('AudioCatalog: newer one saved');
          })
          .catchError((Object error) {
            debugPrint('AudioCatalog: kept current catalog ($error)');
          }),
    );
    final playbackQueue = AudioQueue(
      defaultReciter,
      const AyahPosition(1, 1),
      AyahPosition(lastSurah.number, lastSurah.ayahCount),
      quranMetadata: quranMetadata,
      audioDirectory: reciterAudioDirectory(audioRoot, defaultReciter),
      timings: recitationTimings,
    );
    final playback = AudioPlaybackService(
      queue: playbackQueue,
      engine: JustAudioPlayerEngine(),
    );
    final audioDownloader = HttpAudioDownloader();
    final playbackState = PlaybackStateRepository(playback);
    // Per-ayah sheikhs' downloads moved from named folders to id folders
    // (`tafsir_per_ayah/sh_umar_faruq` → `tafsir_per_ayah/3`) when the server
    // went to `/Tafsiir/<id>/`; the files themselves are the same.
    for (final sheikh in PerAyahTafsirReciters.all) {
      final legacyFolder = sheikh.legacyFolder;
      if (legacyFolder == null) continue;
      final root = p.join(supportDir.path, 'tafsir_per_ayah');
      final old = Directory(p.join(root, legacyFolder));
      final current = Directory(p.join(root, sheikh.folder));
      try {
        if (await old.exists() && !await current.exists()) {
          await old.rename(current.path);
        }
      } on FileSystemException catch (error) {
        debugPrint('Tafsir: ${sheikh.legacyFolder} not moved ($error)');
      }
    }
    final tafsirPlayback = TafsirPlaybackController(
      playback: playback,
      timings: TafsirTimingDatabaseDataSource(userDatabase),
      store: tafsirStore,
      timedStores: timedTafsirStores,
      // A per-ayah sheikh fetches the same page/surah/juz around where he
      // starts that recitation does; read live, so a change in Settings
      // applies from the next ayah started.
      downloadAmount: appSettings.getDownloadAmount,
      onReciterChosen: (reciter) =>
          unawaited(appSettings.setLastTafsirReciterId(reciter.id)),
      onLineupChosen: (lineup) => unawaited(
        appSettings.setTafsirLineup([
          for (final entry in lineup) (entry.reciter.id, entry.repeats),
        ]),
      ),
      // Each in a folder of his own beside `tafsir/`, never inside it: the
      // prune above clears every file there the timings do not name.
      perAyahReciters: {
        for (final sheikh in PerAyahTafsirReciters.all)
          sheikh.reciter: TafsirAudioStore(
            directory: Directory(
              p.join(supportDir.path, 'tafsir_per_ayah', sheikh.folder),
            ),
            config: sheikh.audioConfig,
          ),
      },
    );
    // The Sheikh last chosen stays chosen across launches. One no longer on
    // offer (removed from the app) leaves Sheekh Abdiqani, the default.
    // A choice saved under the old ids (201–206) is moved to its new one.
    final storedTafsirReciter = appSettings.getLastTafsirReciterId();
    final savedTafsirReciter = storedTafsirReciter == null
        ? null
        : PerAyahTafsirReciters.currentIdFor(storedTafsirReciter);
    if (savedTafsirReciter != null &&
        savedTafsirReciter != storedTafsirReciter) {
      await appSettings.setLastTafsirReciterId(savedTafsirReciter);
    }
    if (savedTafsirReciter != null) {
      try {
        final offered = await tafsirPlayback.reciters();
        // The saved lineup (several sheikhs, each with his repeats) when it
        // still has a sheikh on offer; otherwise just the last one chosen.
        final savedLineup = <TafsirLineupEntry>[
          for (final (id, repeats) in appSettings.getTafsirLineup())
            for (final reciter in offered)
              if (reciter.id == PerAyahTafsirReciters.currentIdFor(id))
                TafsirLineupEntry(reciter, repeats),
        ];
        if (savedLineup.isNotEmpty &&
            savedLineup.first.reciter.id == savedTafsirReciter) {
          await tafsirPlayback.setLineup(savedLineup);
        } else {
          for (final reciter in offered) {
            if (reciter.id == savedTafsirReciter) {
              await tafsirPlayback.selectReciter(reciter);
            }
          }
        }
      } on Object catch (error) {
        debugPrint(
          'TafsirPlaybackController: last Sheikh not restored ($error)',
        );
      }
    }
    // Its own player beside recitation's (see the class doc), fetching into
    // the cache folder the system may clear when space runs short: every
    // file is one tap away on the server again.
    // Where each hadith is explained in the recorded lessons: the copy held
    // now, then any newer one published on the server.
    final hadithExplanations = HadithTafsirTimings(
      file: File(p.join(supportDir.path, 'hadith_tafsir_timings.json')),
      server: timingFiles,
    );
    unawaited(
      hadithExplanations
          .load()
          .then((_) => hadithExplanations.sync())
          .then((updated) {
            if (updated) debugPrint('HadithTafsirTimings: updated');
          })
          .catchError((Object error) {
            debugPrint('HadithTafsirTimings: kept current timings ($error)');
          }),
    );
    final hadithAudio = HadithAudioController(
      explanations: hadithExplanations,
      engine: JustAudioPlayerEngine(),
      cacheDirectory: Directory(
        p.join((await getTemporaryDirectory()).path, 'hadith_audio'),
      ),
      recitation: playbackState,
      tafsir: tafsirPlayback,
      prefs: prefs,
    );

    final translationRepository = SomaliTranslationRepository(
      inner: TranslationRepositoryImpl(
        api: QuranEncApi(),
        cache: TranslationCacheDataSource(userDatabase),
        prefs: prefs,
      ),
      somali: BundledSomaliTranslation(database),
    );

    final dependencies = await resolve(
      prefs: prefs,
      pagesWhole: await pagesWholeFuture,
      quranMetadata: quranMetadata,
      pages: pages,
      bookmarks: bookmarks,
      tags: tags,
      readingSessions: readingSessions,
      wordNotes: wordNotes,
      hadithNotes: hadithNotes,
      hadithTags: hadithTags,
      hadithBookmarks: HadithBookmarkRepositoryImpl(userDatabase),
      backup: QuranBackupService(userDatabase, quranMetadata, prefs: prefs),
      readingProgress: readingProgress,
      settings: SettingsRepositoryImpl(prefs),
      tasbih: TasbihRepositoryImpl(prefs),
      calendarNotes: CalendarNoteRepositoryImpl(prefs),
      adkar: adkar,
      initialAdkarCategories: await adkarCategoriesFuture,
      hadith: hadith,
      initialHadithBooks: await hadithBooksFuture,
      hadithProgress: hadithProgress,
      appSettings: appSettings,
      readingPreferences: readingPreferences,
      playback: playback,
      playbackState: playbackState,
      audioDownloader: audioDownloader,
      audioManagerDownloader: HttpAudioDownloader(),
      freeSpaceProvider: DeviceFreeSpaceProvider(),
      audioDownloadRepository: audioDownloadRepository,
      audioRoot: audioRoot,
      reciters: reciters,
      tafsirPlayback: tafsirPlayback,
      tafsirDownloads: [
        TafsirDownloadManager(
          store: tafsirStore,
          timings: tafsirTimings,
          freeSpace: DeviceFreeSpaceProvider(),
          prefs: prefs,
        ),
        for (final sheikh in TimedTafsirReciters.all)
          TafsirDownloadManager(
            store: timedTafsirStores[sheikh.reciter.id]!,
            timings: tafsirTimings,
            freeSpace: DeviceFreeSpaceProvider(),
            prefs: prefs,
            reciterId: sheikh.reciter.id,
            reciterName: sheikh.reciter.name,
            partBytes: sheikh.approxLessonBytes,
          ),
      ],
      hadithAudio: hadithAudio,
      translationRepository: translationRepository,
    );
    await firstPageFuture;
    return dependencies;
  }

  /// Decodes [page] into [pages]' memory, when its files are on this device
  /// (startup never goes to the network for them). Never fails and never
  /// holds startup for long: an app started with no screen (see `main.dart`)
  /// may have nothing to decode with.
  static Future<void> _decodeFirstPage(
    MushafPageStore pages, {
    required int page,
  }) async {
    try {
      if (!pages.isOnDisk(page)) return;
      await pages.render(page).timeout(const Duration(milliseconds: 700));
    } on Object catch (error) {
      debugPrint('MushafPageStore: first page not decoded yet ($error)');
    }
  }

  /// Reads startup state from the given repositories.
  ///
  /// [prefs] backs the initial-download completion flag ([MushafDownloadController]).
  /// [quranMetadata] must already be loaded — [bootstrap] does that, and tests
  /// load it once for the whole suite. [audioRoot] must be the same directory
  /// [playback]'s own queue was built against — [reciterSelection] resolves
  /// every reciter's audio folder underneath it, and a mismatch would have the
  /// picker looking for downloads in the wrong place. [pagesWhole] is the
  /// download controller's `knownWhole`.
  static Future<AppDependencies> resolve({
    required SharedPreferences prefs,
    required QuranMetadataRepository quranMetadata,
    required MushafPageStore pages,
    bool? pagesWhole,
    @visibleForTesting MushafDownloadController? mushafDownload,
    @visibleForTesting MushafEditionDownloader? mushafEdition,
    required BookmarkRepository bookmarks,
    required TagRepository tags,
    required WordNoteRepository wordNotes,
    HadithNoteRepository? hadithNotes,
    HadithTagRepository? hadithTags,
    HadithBookmarkRepository? hadithBookmarks,
    QuranBackupService? backup,
    required ReadingProgressRepository readingProgress,
    required SettingsRepository settings,
    required TasbihRepository tasbih,
    required CalendarNoteRepository calendarNotes,
    AdkarRepository? adkar,
    List<AdkarCategory> initialAdkarCategories = const [],
    HadithRepository? hadith,
    List<HadithBook> initialHadithBooks = const [],
    HadithProgressRepository? hadithProgress,
    required AppSettings appSettings,
    required ReadingPreferencesRepository readingPreferences,
    required AudioPlaybackService playback,
    required PlaybackStateRepository playbackState,
    required AudioDownloader audioDownloader,
    // The Audio Manager's own: cancelling Play's download aborts every
    // transfer on its downloader, which must not cut a reciter's bulk
    // download short. Defaults to [audioDownloader] (tests).
    AudioDownloader? audioManagerDownloader,
    required FreeSpaceProvider freeSpaceProvider,
    required AudioDownloadRepository audioDownloadRepository,
    required Directory audioRoot,
    ReciterRepository reciters = const ReciterRepositoryImpl(),
    TafsirPlaybackController? tafsirPlayback,
    List<TafsirDownloadManager> tafsirDownloads = const [],
    HadithAudioController? hadithAudio,
    TranslationRepository? translationRepository,
    ReadingSessionRepository? readingSessions,
  }) async {
    // Falls back to an in-memory store when a caller (a widget test that has
    // no need of sessions) does not supply one — the same shape as
    // [_UnavailableTranslationRepository] below, but usable rather than
    // throwing, since the reader always reads [initialReadingSessions] on
    // the first frame rather than only when a screen is opened.
    final sessionsRepository =
        readingSessions ?? const _InMemoryReadingSessionRepository();

    // Same reasoning for the Hadith position: a widget test that never opens
    // a hadith shouldn't have to supply a store for one, and one that does
    // still gets a working (if session-scoped) position to restore from.
    final hadithProgressRepository =
        hadithProgress ?? _InMemoryHadithProgressRepository();

    // None of these reads depends on another — started together so they run
    // concurrently instead of one full round-trip at a time.
    final bookmarksFuture = bookmarks.getBookmarks();
    final tagsFuture = tags.getTags();
    final sessionsFuture = sessionsRepository.getSessions();
    final lastReadPageFuture = readingProgress.getLastReadPage();
    final lastHadithPositionFuture = hadithProgressRepository.getLastPosition();
    final themeModeFuture = settings.getThemeMode();
    final languageFuture = settings.getAppLanguage();
    final translationKeyFuture = settings.getSelectedTranslation();
    final readerModeFuture = settings.getReaderMode();

    final initialBookmarks = await bookmarksFuture;
    final initialTags = await tagsFuture;
    final initialReadingSessions = await sessionsFuture;
    final lastReadPage = await lastReadPageFuture;
    final lastHadithPosition = await lastHadithPositionFuture;
    final initialThemeMode = await themeModeFuture;
    final initialLanguage = await languageFuture;
    final initialTranslationKey = await translationKeyFuture;
    final initialReaderMode = await readerModeFuture;

    final audioManager = AudioManagerController(
      reciters: reciters,
      downloads: audioDownloadRepository,
      downloader: audioManagerDownloader ?? audioDownloader,
      freeSpaceProvider: freeSpaceProvider,
      quranMetadata: quranMetadata,
      audioRoot: audioRoot,
      // The same timings playback reads, so a new database shows at once.
      timings: playback.queue.timings,
    );

    return AppDependencies(
      quranMetadata: quranMetadata,
      pages: pages,
      mushafDownload:
          mushafDownload ??
          MushafDownloadController(
            store: pages,
            freeSpace: DeviceFreeSpaceProvider(),
            knownWhole: pagesWhole,
          ),
      mushafEdition: mushafEdition ?? _madaniDownloader(pages),
      bookmarks: bookmarks,
      tags: tags,
      readingSessions: sessionsRepository,
      wordNotes: wordNotes,
      hadithNotes: hadithNotes ?? const _InMemoryHadithNoteRepository(),
      hadithTags: hadithTags ?? const _InMemoryHadithTagRepository(),
      hadithBookmarks: hadithBookmarks ?? _InMemoryHadithBookmarkRepository(),
      hadithSearchHistory: HadithSearchHistory(prefs),
      backup: backup,
      readingProgress: readingProgress,
      activity: ActivityRepositoryImpl(prefs),
      tasbih: tasbih,
      calendarNotes: calendarNotes,
      adkar: adkar ?? const _InMemoryAdkarRepository(),
      initialAdkarCategories: initialAdkarCategories,
      hadith: hadith ?? const _InMemoryHadithRepository(),
      initialHadithBooks: initialHadithBooks,
      hadithProgress: hadithProgressRepository,
      lastHadithPosition: lastHadithPosition,
      settings: settings,
      appSettings: appSettings,
      readingPreferences: readingPreferences,
      playback: playback,
      playbackState: playbackState,
      audioDownloader: audioDownloader,
      freeSpaceProvider: freeSpaceProvider,
      audioDownloadRepository: audioDownloadRepository,
      reciterSelection: ReciterSelectionController(
        reciters: reciters,
        downloads: audioDownloadRepository,
        playback: playback,
        appSettings: appSettings,
        quranMetadata: quranMetadata,
        audioRoot: audioRoot,
      ),
      audioDownloadController: AudioDownloadController(
        playback: playback,
        playbackState: playbackState,
        appSettings: appSettings,
        quranMetadata: quranMetadata,
        downloader: audioDownloader,
        freeSpaceProvider: freeSpaceProvider,
        downloadRegistry: audioDownloadRepository,
      ),
      audioManager: audioManager,
      reciterDownloads: ReciterDownloadManager(
        audio: audioManager,
        prefs: prefs,
      ),
      tafsirPlayback: tafsirPlayback,
      tafsirDownloads: tafsirDownloads,
      hadithAudio: hadithAudio,
      initialBookmarks: initialBookmarks,
      initialTags: initialTags,
      initialReadingSessions: initialReadingSessions,
      lastReadPage: lastReadPage,
      initialThemeMode: initialThemeMode,
      initialLanguage: initialLanguage,
      initialTranslationKey: initialTranslationKey,
      initialReaderMode: initialReaderMode,
      translationRepository:
          translationRepository ?? const _UnavailableTranslationRepository(),
    );
  }

  /// The Madani Mushaf's downloader, which asks the host once at launch
  /// whether it has published a newer set than the one on this device, and
  /// if so brings it in beside the pages being read.
  static MushafEditionDownloader _madaniDownloader(MushafPageStore pages) {
    final downloader = MushafEditionDownloader(
      store: pages,
      freeSpace: DeviceFreeSpaceProvider(),
    );
    unawaited(downloader.checkForUpdate());
    return downloader;
  }

  /// Creates and activates a "My Reading" session at wherever this device
  /// last left off, if it has no sessions at all yet — so the Sessions
  /// screen, and the reader's own position tracking, always have an active
  /// session to work with from the very first launch.
  static Future<void> _ensureDefaultReadingSession({
    required ReadingSessionRepository readingSessions,
    required ReadingProgressRepository readingProgress,
    required ReadingPreferencesRepository readingPreferences,
    required QuranMetadataRepository quranMetadata,
  }) async {
    // Hadith and Fiqh sessions don't count: they hold no Mushaf position.
    final existing = await readingSessions.getSessions();
    if (existing.any((session) => session.isMushaf)) return;

    final lastReadPage = await readingProgress.getLastReadPage();
    final page = quranMetadata.getPage(lastReadPage ?? Mushaf.firstPage);
    final now = DateTime.now();
    final session = ReadingSession(
      id: 'default-${now.microsecondsSinceEpoch}',
      title: 'My Reading',
      lastSurah: page.startSurahId,
      lastAyah: page.startAyahNumber,
      lastPage: page.pageNumber,
      readingMode: readingPreferences.getScrollingMode(),
      createdAt: now,
      lastReadAt: now,
      isActive: true,
    );
    await readingSessions.saveSession(session);
    await readingSessions.activate(session.id);
  }
}

/// The stand-in [TranslationRepository] used when [AppDependencies.resolve] is
/// called without one — only in tests that never open Translation Mode.
/// Production always supplies the real [TranslationRepositoryImpl].
class _UnavailableTranslationRepository implements TranslationRepository {
  const _UnavailableTranslationRepository();

  @override
  Future<List<TranslationEdition>> listEditions() async =>
      throw const TranslationUnavailable('translations not configured');

  @override
  Future<List<TranslatedAyah>> getSurah(String editionKey, int surah) async =>
      throw const TranslationUnavailable('translations not configured');

  @override
  Future<Map<String, int>> cachedSuraCounts() async => const {};

  @override
  Future<void> downloadEdition(
    String editionKey, {
    void Function(int done, int total)? onProgress,
  }) async => throw const TranslationUnavailable('translations not configured');
}

/// The stand-in [ReadingSessionRepository] used when [AppDependencies.resolve]
/// is called without one — only in widget tests that never open the Sessions
/// screen. Production always supplies the real [ReadingSessionRepositoryImpl].
/// Kept usable rather than throwing, unlike [_UnavailableTranslationRepository]:
/// the reader reads [AppDependencies.initialReadingSessions] on every first
/// frame, not only when a screen is opened, so a test wiring the app this way
/// still needs a session list — an empty one.
class _InMemoryReadingSessionRepository implements ReadingSessionRepository {
  const _InMemoryReadingSessionRepository();

  @override
  Future<List<ReadingSession>> getSessions() async => const [];

  @override
  Future<ReadingSession> saveSession(ReadingSession session) async => session;

  @override
  Future<bool> deleteSession(String id) async => false;

  @override
  Future<ReadingSession?> activate(String id) async => null;
}

/// The stand-in [AdkarRepository] used when [AppDependencies.resolve] is
/// called without one — only in widget tests that never open the Adkar
/// tool, which is the only caller that has no real [AdkarDatabaseDataSource]
/// to hand `resolve` (production always builds a real
/// [AdkarRepositoryImpl] in [bootstrap]). Kept usable rather than throwing,
/// the same reasoning as [_InMemoryReadingSessionRepository]: an empty
/// catalog and no favorites/counts is a valid, harmless state, not an
/// error.
class _InMemoryAdkarRepository implements AdkarRepository {
  const _InMemoryAdkarRepository();

  @override
  Future<List<AdkarCategory>> loadCategories() async => const [];

  @override
  Set<int> getFavoriteCategoryIds() => const {};

  @override
  Future<void> setCategoryFavorite(
    int categoryId, {
    required bool value,
  }) async {}

  @override
  int getCount(String key) => 0;

  @override
  Future<void> saveCount(String key, int count) async {}

  @override
  Future<void> resetCategoryCounts(int categoryId) async {}

  @override
  bool getShowTranslation() => true;

  @override
  Future<void> setShowTranslation({required bool value}) async {}
}

/// The stand-in [HadithRepository] used when [AppDependencies.resolve] is
/// called without one — only in widget tests that never open the Hadith
/// feature, the same reasoning as [_InMemoryAdkarRepository].
class _InMemoryHadithRepository implements HadithRepository {
  const _InMemoryHadithRepository();

  @override
  Future<List<HadithBook>> getBooks() async => const [];

  @override
  Future<List<HadithChapter>> getChapters(int bookId) async => const [];

  @override
  Future<List<HadithBaab>> getBaabs(int chapterId) async => const [];

  @override
  Future<List<Hadith>> getHadiths(int chapterId) async => const [];

  @override
  Future<List<Hadith>> getHadithsForBook(int bookId) async => const [];

  @override
  Future<Hadith?> getHadith(int id) async => null;

  @override
  Future<Hadith?> getDailyHadith(int dayIndex, {int? bookId}) async => null;

  @override
  Future<Map<int, Hadith>> getHadithsByIds(Iterable<int> ids) async => const {};

  @override
  Future<Map<String, Hadith>> getHadithsByKeys(Iterable<String> keys) async =>
      const {};

  @override
  Future<int?> getIdEpoch() async => null;

  @override
  Future<List<HadithGradeRecord>> getGrades(Hadith hadith) async => const [];

  @override
  Future<List<Hadith>> getRelatedNarrations(Hadith hadith) async => const [];

  @override
  Future<List<HadithChainLink>> getChain(Hadith hadith) async => const [];

  @override
  Future<NarratorProfile?> getNarrator(int narratorId) async => null;

  @override
  Future<List<NarratorCriticOpinion>> getCriticOpinions(int narratorId) async =>
      const [];

  @override
  Future<List<RelatedNarration>> getRelatedHadiths(Hadith hadith) async =>
      const [];

  @override
  Future<HadithMarkup?> getMarkup(Hadith hadith) async => null;

  @override
  Future<String?> getSharh(Hadith hadith) async => null;

  @override
  Future<String?> getGharibMeaning(int gharibId) async => null;

  @override
  Future<String?> getFootnote(int footnoteId) async => null;

  @override
  Future<List<Hadith>> search(String query, {int limit = 50}) async => const [];

  @override
  Future<List<Hadith>> searchByNumber(int number, {int limit = 50}) async =>
      const [];

  @override
  Future<List<Hadith>> searchNarrators(String query, {int limit = 50}) async =>
      const [];

  @override
  Future<List<HadithBaabMatch>> searchBaabs(
    String query, {
    int limit = 50,
  }) async => const [];
}

/// The stand-in [HadithProgressRepository] used when
/// [AppDependencies.resolve] is called without one — see the note there.
/// Unlike its siblings this one does remember what it is given: a screen
/// under test that reads a hadith and then reopens its chapter should see
/// the position restored, which a repository that dropped every write could
/// never show.
class _InMemoryHadithProgressRepository implements HadithProgressRepository {
  HadithReadingPosition? _position;

  @override
  Future<HadithReadingPosition?> getLastPosition() async => _position;

  @override
  Future<void> savePosition(HadithReadingPosition position) async {
    _position = position;
  }

  @override
  Future<void> clearPosition() async {
    _position = null;
  }
}

/// The stand-in [HadithNoteRepository] used when [AppDependencies.resolve]
/// is called without one — only in widget tests that never open the
/// Hadith notes tab, the same reasoning as [_InMemoryHadithRepository].
class _InMemoryHadithNoteRepository implements HadithNoteRepository {
  const _InMemoryHadithNoteRepository();

  @override
  Future<List<HadithNote>> getNotesForHadith(int hadithId) async => const [];

  @override
  Future<HadithNote> addNote({
    required int hadithId,
    required String text,
    String? hadithKey,
  }) async {
    final now = DateTime.now();
    return HadithNote(
      hadithId: hadithId,
      text: text,
      createdAt: now,
      updatedAt: now,
    );
  }

  @override
  Future<HadithNote> updateNote({required int id, required String text}) async {
    final now = DateTime.now();
    return HadithNote(
      id: id,
      hadithId: 0,
      text: text,
      createdAt: now,
      updatedAt: now,
    );
  }

  @override
  Future<bool> deleteNote(int id) async => false;
}

/// The stand-in [HadithTagRepository] used when [AppDependencies.resolve]
/// is called without one — only in widget tests that never open the
/// Hadith long-press menu's Tag action, the same reasoning as
/// [_InMemoryHadithNoteRepository].
class _InMemoryHadithTagRepository implements HadithTagRepository {
  const _InMemoryHadithTagRepository();

  @override
  Future<List<Tag>> getTagsForHadith(int hadithId) async => const [];

  @override
  Future<void> tagHadith({
    required int tagId,
    required int hadithId,
    String? hadithKey,
  }) async {}

  @override
  Future<bool> untagHadith({required int tagId, required int hadithId}) async =>
      false;
}

/// The page shape for this device: the reading window's height ÷ width (the
/// display minus the system bars and the two label bands), within the limits
/// of [MushafWidth.pageRatioFor]. Falls back to the tallest shape when there
/// is no display yet (tests).
double _readingWindowPageRatio() {
  final views = ui.PlatformDispatcher.instance.views;
  if (views.isEmpty) return MushafWidth.maxPageRatio;
  final view = views.first;
  final dpr = view.devicePixelRatio;
  if (dpr <= 0) return MushafWidth.maxPageRatio;
  final width = view.physicalSize.width / dpr;
  final height =
      (view.physicalSize.height - view.padding.top - view.padding.bottom) / dpr;
  if (width <= 0 || height <= 0) return MushafWidth.maxPageRatio;
  return MushafWidth.pageRatioFor(
    QuranPageMetadata.contentHeightFor(height) / width,
  );
}

/// The stand-in [HadithBookmarkRepository] used when [AppDependencies.resolve]
/// is called without one — only in widget tests: bookmarks last as long as
/// the test.
class _InMemoryHadithBookmarkRepository implements HadithBookmarkRepository {
  final _bookmarks = <HadithBookmark>[];

  @override
  Future<List<HadithBookmark>> getBookmarks() async => List.of(_bookmarks);

  @override
  Future<void> addBookmark({required int hadithId, String? hadithKey}) async {
    if (_bookmarks.any((b) => b.hadithId == hadithId)) return;
    _bookmarks.insert(
      0,
      HadithBookmark(hadithId: hadithId, createdAt: DateTime.now()),
    );
  }

  @override
  Future<bool> removeBookmark(int hadithId) async {
    final before = _bookmarks.length;
    _bookmarks.removeWhere((b) => b.hadithId == hadithId);
    return _bookmarks.length < before;
  }
}
