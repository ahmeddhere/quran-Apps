import 'package:shared_preferences/shared_preferences.dart';

import '../core/database/app_database.dart';
import '../core/database/quran_database.dart';
import '../features/audio/data/audio_database_data_source.dart';
import '../features/audio/data/audio_download_table.dart';
import '../features/audio/data/audio_repository_impl.dart';
import '../features/audio/data/download_manager.dart';
import '../features/audio/data/everyayah_client.dart';
import '../features/audio/data/playback_controller.dart';
import '../features/audio/domain/audio_repository.dart';
import '../features/bookmarks/data/bookmark_database_data_source.dart';
import '../features/bookmarks/data/bookmark_repository_impl.dart';
import '../features/bookmarks/data/bookmark_table.dart';
import '../features/bookmarks/data/legacy_bookmark_store.dart';
import '../features/bookmarks/domain/bookmark.dart';
import '../features/bookmarks/domain/bookmark_repository.dart';
import '../features/quran/data/mushaf_page_store.dart';
import '../features/quran/data/quran_database_data_source.dart';
import '../features/quran/data/quran_metadata_repository_impl.dart';
import '../features/quran/domain/quran_metadata_repository.dart';
import '../features/reading_progress/data/reading_progress_repository_impl.dart';
import '../features/reading_progress/domain/reading_progress_repository.dart';
import '../features/settings/data/settings_repository_impl.dart';
import '../features/settings/domain/settings_repository.dart';

/// Everything the widget tree needs, wired up and already hydrated.
///
/// Reading the stored state here rather than in the widgets means the first
/// frame is already correct — no spinners, no post-frame loads, and no flash of
/// the wrong theme.
class AppDependencies {
  final QuranMetadataRepository quranMetadata;

  /// Renders Mushaf pages and keeps what it renders — the app ships none.
  final MushafPageStore pages;
  final BookmarkRepository bookmarks;
  final ReadingProgressRepository readingProgress;
  final SettingsRepository settings;
  final AudioRepository audioRepository;
  final EveryAyahClient everyAyahClient;
  final DownloadManager downloadManager;
  final PlaybackController playbackController;

  /// State read at startup, used to seed the providers.
  final List<Bookmark> initialBookmarks;

  /// Where this device left off, or null if it has never read a page — which
  /// is what decides whether the app opens on the index or on the Mushaf.
  final int? lastReadPage;

  final AppThemeMode initialThemeMode;

  /// The reciter chosen for audio downloads, or null if none has been chosen
  /// yet — which is what decides whether the reciter menu row shows a name
  /// or an invitation to pick one.
  final String? initialReciterKey;

  /// The translation edition chosen in translation settings, or null if none
  /// has been chosen yet.
  final String? initialTranslationKey;

  const AppDependencies({
    required this.quranMetadata,
    required this.pages,
    required this.bookmarks,
    required this.readingProgress,
    required this.settings,
    required this.audioRepository,
    required this.everyAyahClient,
    required this.downloadManager,
    required this.playbackController,
    required this.initialBookmarks,
    required this.lastReadPage,
    required this.initialThemeMode,
    required this.initialReciterKey,
    required this.initialTranslationKey,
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
      migrations: [...BookmarkTable.migrations, ...AudioDownloadTable.migrations],
    );
    // Awaited here, before the first frame, so the reader has somewhere to ask
    // for a page from the moment it is built. What is *not* awaited is the
    // 604-page shape index behind it — see [MushafPageStore.open].
    final pages = await MushafPageStore.open();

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

    final audioRepository = AudioRepositoryImpl(
      AudioDatabaseDataSource(userDatabase),
    );
    final everyAyahClient = EveryAyahClient();

    return resolve(
      quranMetadata: quranMetadata,
      pages: pages,
      bookmarks: bookmarks,
      readingProgress: ReadingProgressRepositoryImpl(prefs),
      settings: SettingsRepositoryImpl(prefs),
      audioRepository: audioRepository,
      everyAyahClient: everyAyahClient,
      downloadManager: DownloadManager(
        audioRepository: audioRepository,
        client: everyAyahClient,
        quranMetadata: quranMetadata,
      ),
      playbackController: PlaybackController(
        audioRepository: audioRepository,
        quranMetadata: quranMetadata,
        settings: SettingsRepositoryImpl(prefs),
      ),
    );
  }

  /// Reads startup state from the given repositories.
  ///
  /// [quranMetadata] must already be loaded — [bootstrap] does that, and tests
  /// load it once for the whole suite.
  static Future<AppDependencies> resolve({
    required QuranMetadataRepository quranMetadata,
    required MushafPageStore pages,
    required BookmarkRepository bookmarks,
    required ReadingProgressRepository readingProgress,
    required SettingsRepository settings,
    required AudioRepository audioRepository,
    required EveryAyahClient everyAyahClient,
    required DownloadManager downloadManager,
    required PlaybackController playbackController,
  }) async {
    final initialReciterKey = await settings.getSelectedReciter();
    // Seeds the manager's progress from the database up front, so the
    // download banner shows the real state on the very first frame rather
    // than flashing empty before an async load lands.
    if (initialReciterKey != null) {
      await downloadManager.loadProgress(initialReciterKey);
    }
    await playbackController.loadInitialPosition();

    return AppDependencies(
      quranMetadata: quranMetadata,
      pages: pages,
      bookmarks: bookmarks,
      readingProgress: readingProgress,
      settings: settings,
      audioRepository: audioRepository,
      everyAyahClient: everyAyahClient,
      downloadManager: downloadManager,
      playbackController: playbackController,
      initialBookmarks: await bookmarks.getBookmarks(),
      lastReadPage: await readingProgress.getLastReadPage(),
      initialThemeMode: await settings.getThemeMode(),
      initialReciterKey: initialReciterKey,
      initialTranslationKey: await settings.getSelectedTranslation(),
    );
  }
}
