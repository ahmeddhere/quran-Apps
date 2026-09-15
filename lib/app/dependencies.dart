import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/database/app_database.dart';
import '../core/database/quran_database.dart';
import '../features/audio/data/audio_download_controller.dart';
import '../features/audio/data/audio_download_database_data_source.dart';
import '../features/audio/data/audio_download_repository_impl.dart';
import '../features/audio/data/audio_download_table.dart';
import '../features/audio/data/audio_manager_controller.dart';
import '../features/audio/data/audio_playback_service.dart';
import '../features/audio/data/audio_queue.dart';
import '../features/audio/data/device_free_space_provider.dart';
import '../features/audio/data/http_audio_downloader.dart';
import '../features/audio/data/just_audio_player_engine.dart';
import '../features/audio/data/playback_state_repository.dart';
import '../features/audio/data/reciter_audio_directory.dart';
import '../features/audio/data/reciter_repository_impl.dart';
import '../features/audio/data/reciter_selection_controller.dart';
import '../features/audio/domain/audio_download_repository.dart';
import '../features/audio/domain/audio_downloader.dart';
import '../features/audio/domain/ayah_position.dart';
import '../features/audio/domain/free_space_provider.dart';
import '../features/bookmarks/data/bookmark_database_data_source.dart';
import '../features/bookmarks/data/bookmark_repository_impl.dart';
import '../features/bookmarks/data/bookmark_table.dart';
import '../features/bookmarks/data/legacy_bookmark_store.dart';
import '../features/bookmarks/domain/bookmark.dart';
import '../features/bookmarks/domain/bookmark_repository.dart';
import '../features/notes/data/word_note_database_data_source.dart';
import '../features/notes/data/word_note_repository_impl.dart';
import '../features/notes/data/word_note_table.dart';
import '../features/notes/domain/word_note_repository.dart';
import '../features/quran/data/mushaf_download_controller.dart';
import '../features/quran/data/mushaf_page_store.dart';
import '../features/quran/data/quran_database_data_source.dart';
import '../features/quran/data/quran_image_client.dart';
import '../features/quran/data/quran_image_config.dart';
import '../features/quran/data/quran_metadata_repository_impl.dart';
import '../features/quran/domain/quran_metadata_repository.dart';
import '../features/quran/presentation/widgets/quran_page_metadata.dart';
import '../features/reading_progress/data/reading_progress_repository_impl.dart';
import '../features/reading_progress/domain/reading_progress_repository.dart';
import '../features/settings/data/app_settings.dart';
import '../features/settings/data/reading_preferences_repository_impl.dart';
import '../features/settings/data/settings_repository_impl.dart';
import '../features/settings/domain/reading_preferences_repository.dart';
import '../features/settings/domain/settings_repository.dart';
import '../features/tags/data/ayah_tag_table.dart';
import '../features/tags/data/tag_database_data_source.dart';
import '../features/tags/data/tag_repository_impl.dart';
import '../features/tags/data/tag_table.dart';
import '../features/tags/domain/tag.dart';
import '../features/tags/domain/tag_repository.dart';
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

  /// Renders Mushaf pages and keeps what it renders — the app ships none.
  final MushafPageStore pages;

  /// Downloads and caches all 604 pages on the first run, and reports progress
  /// while it does — see [MushafDownloadController]. `QuranApp` shows the
  /// loading screen until this is complete.
  final MushafDownloadController mushafDownload;
  final BookmarkRepository bookmarks;
  final TagRepository tags;

  /// The reader's short per-word interlinear notes — see `WordNotesLayer`.
  final WordNoteRepository wordNotes;
  final ReadingProgressRepository readingProgress;
  final SettingsRepository settings;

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

  /// State read at startup, used to seed the providers.
  final List<Bookmark> initialBookmarks;
  final List<Tag> initialTags;

  /// Where this device left off, or null if it has never read a page — which
  /// is what decides whether the app opens on the index or on the Mushaf.
  final int? lastReadPage;

  final AppThemeMode initialThemeMode;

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
    required this.bookmarks,
    required this.tags,
    required this.wordNotes,
    required this.readingProgress,
    required this.settings,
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
    required this.initialBookmarks,
    required this.initialTags,
    required this.lastReadPage,
    required this.initialThemeMode,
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
    final prefs = await SharedPreferences.getInstance();
    final database = await QuranDatabase.instance();
    final userDatabase = await AppDatabase.instance(
      migrations: [
        ...BookmarkTable.migrations,
        ...TagTable.migrations,
        ...AyahTagTable.migrations,
        ...AudioDownloadTable.migrations,
        ...WordNoteTable.migrations,
        ...TranslationCacheTable.migrations,
      ],
    );
    // Awaited here, before the first frame, so the reader has somewhere to ask
    // for a page from the moment it is built. The only network call it makes up
    // front is the server manifest (a few hundred bytes); page images stream in
    // on demand and are cached to disk — see [MushafPageStore.open].
    final pages = await MushafPageStore.open(
      client: QuranImageClient(baseUrl: QuranImageConfig.dev.baseUrl),
      // The shape of the window a page is read in, so the server lays every
      // page out to cover it rather than to the Mushaf's natural 1:φ — which
      // a phone panel, being half again taller than that, would letterbox.
      // Read here rather than inside the store because it is the reader's own
      // framing that decides it (see [QuranPageMetadata]), and the store sits
      // below the presentation layer.
      readingAspect: QuranPageMetadata.readingAspectForDisplay(),
      // Lets a failed manifest fetch fall back to the last version this
      // device fully downloaded instead of an empty "unknown" cache — see
      // [MushafPageStore.open].
      prefs: prefs,
    );

    final quranMetadata = QuranMetadataRepositoryImpl(
      QuranDatabaseDataSource(database),
    );
    // Hydrate the page/Surah/Juz' cache up front so the reader can look pages
    // up synchronously while swiping.
    await quranMetadata.load();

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

    final wordNotes = WordNoteRepositoryImpl(
      WordNoteDatabaseDataSource(userDatabase),
    );

    final audioDownloadRepository = AudioDownloadRepositoryImpl(
      AudioDownloadDatabaseDataSource(userDatabase),
    );

    final appSettings = AppSettings(prefs);

    // The session every screen finds in place from launch: whichever
    // reciter this device last selected (see [AppSettings.setLastReciterKey]),
    // or the catalog's first entry on a device that has never chosen one —
    // never the first entry overriding a real choice.
    final defaultReciter = const ReciterRepositoryImpl().resolveActiveReciter(
      appSettings.getLastReciterKey(),
    );
    final lastSurah = quranMetadata.getSurahs().last;
    final supportDir = await getApplicationSupportDirectory();
    final audioRoot = Directory(p.join(supportDir.path, 'audio'));
    final playbackQueue = AudioQueue(
      defaultReciter,
      const AyahPosition(1, 1),
      AyahPosition(lastSurah.number, lastSurah.ayahCount),
      quranMetadata: quranMetadata,
      audioDirectory: reciterAudioDirectory(audioRoot, defaultReciter),
    );
    final playback = AudioPlaybackService(
      queue: playbackQueue,
      engine: JustAudioPlayerEngine(),
    );

    final translationRepository = SomaliTranslationRepository(
      inner: TranslationRepositoryImpl(
        api: QuranEncApi(),
        cache: TranslationCacheDataSource(userDatabase),
        prefs: prefs,
      ),
    );

    return resolve(
      prefs: prefs,
      quranMetadata: quranMetadata,
      pages: pages,
      bookmarks: bookmarks,
      tags: tags,
      wordNotes: wordNotes,
      readingProgress: ReadingProgressRepositoryImpl(prefs),
      settings: SettingsRepositoryImpl(prefs),
      appSettings: appSettings,
      readingPreferences: ReadingPreferencesRepositoryImpl(prefs),
      playback: playback,
      playbackState: PlaybackStateRepository(playback),
      audioDownloader: HttpAudioDownloader(),
      freeSpaceProvider: DeviceFreeSpaceProvider(),
      audioDownloadRepository: audioDownloadRepository,
      audioRoot: audioRoot,
      translationRepository: translationRepository,
    );
  }

  /// Reads startup state from the given repositories.
  ///
  /// [prefs] backs the initial-download completion flag ([MushafDownloadController]).
  /// [quranMetadata] must already be loaded — [bootstrap] does that, and tests
  /// load it once for the whole suite. [audioRoot] must be the same directory
  /// [playback]'s own queue was built against — [reciterSelection] resolves
  /// every reciter's audio folder underneath it, and a mismatch would have the
  /// picker looking for downloads in the wrong place.
  static Future<AppDependencies> resolve({
    required SharedPreferences prefs,
    required QuranMetadataRepository quranMetadata,
    required MushafPageStore pages,
    required BookmarkRepository bookmarks,
    required TagRepository tags,
    required WordNoteRepository wordNotes,
    required ReadingProgressRepository readingProgress,
    required SettingsRepository settings,
    required AppSettings appSettings,
    required ReadingPreferencesRepository readingPreferences,
    required AudioPlaybackService playback,
    required PlaybackStateRepository playbackState,
    required AudioDownloader audioDownloader,
    required FreeSpaceProvider freeSpaceProvider,
    required AudioDownloadRepository audioDownloadRepository,
    required Directory audioRoot,
    TranslationRepository? translationRepository,
  }) async {
    return AppDependencies(
      quranMetadata: quranMetadata,
      pages: pages,
      mushafDownload: MushafDownloadController(store: pages, prefs: prefs),
      bookmarks: bookmarks,
      tags: tags,
      wordNotes: wordNotes,
      readingProgress: readingProgress,
      settings: settings,
      appSettings: appSettings,
      readingPreferences: readingPreferences,
      playback: playback,
      playbackState: playbackState,
      audioDownloader: audioDownloader,
      freeSpaceProvider: freeSpaceProvider,
      audioDownloadRepository: audioDownloadRepository,
      reciterSelection: ReciterSelectionController(
        reciters: const ReciterRepositoryImpl(),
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
      audioManager: AudioManagerController(
        reciters: const ReciterRepositoryImpl(),
        downloads: audioDownloadRepository,
        downloader: audioDownloader,
        freeSpaceProvider: freeSpaceProvider,
        quranMetadata: quranMetadata,
        audioRoot: audioRoot,
      ),
      initialBookmarks: await bookmarks.getBookmarks(),
      initialTags: await tags.getTags(),
      lastReadPage: await readingProgress.getLastReadPage(),
      initialThemeMode: await settings.getThemeMode(),
      initialTranslationKey: await settings.getSelectedTranslation(),
      initialReaderMode: await settings.getReaderMode(),
      translationRepository:
          translationRepository ?? const _UnavailableTranslationRepository(),
    );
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
}
