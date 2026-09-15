import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/constants/mushaf.dart';
import '../core/theme/app_theme.dart';
import '../core/theme/app_tokens.dart';
import '../core/theme/mushaf_colors.dart';
import '../features/audio/data/audio_download_controller.dart';
import '../features/audio/data/audio_manager_controller.dart';
import '../features/audio/data/playback_state_repository.dart';
import '../features/audio/data/reciter_selection_controller.dart';
import '../features/bookmarks/presentation/bookmark_provider.dart';
import '../features/home/presentation/home_screen.dart';
import '../features/notes/domain/word_note_repository.dart';
import '../features/quran/data/mushaf_download_controller.dart';
import '../features/quran/data/mushaf_page_store.dart';
import '../features/quran/domain/quran_metadata_repository.dart';
import '../features/quran/presentation/mushaf_download_screen.dart';
import '../features/quran/presentation/quran_reader_screen.dart';
import '../features/reading_progress/presentation/reading_progress_provider.dart';
import '../features/settings/data/app_settings.dart';
import '../features/settings/presentation/reading_preferences_provider.dart';
import '../features/settings/presentation/theme_provider.dart';
import '../features/tags/domain/tag_repository.dart';
import '../features/tags/presentation/tag_provider.dart';
import '../features/translation/presentation/translation_provider.dart';
import 'dependencies.dart';

/// Publishes the app's repositories and providers, then hands off to the
/// Mushaf index — or, for a reader who has been here before, straight to the
/// page they left off on.
class QuranApp extends StatelessWidget {
  final AppDependencies dependencies;

  const QuranApp({super.key, required this.dependencies});

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        Provider<QuranMetadataRepository>.value(
          value: dependencies.quranMetadata,
        ),
        Provider<AppSettings>.value(value: dependencies.appSettings),
        // What the reciter picker (openable from anywhere) reads the catalog
        // and download state from, and calls to switch the active reciter.
        Provider<ReciterSelectionController>.value(
          value: dependencies.reciterSelection,
        ),
        // What the Audio Manager screens read the reciter catalog from, and
        // call to download or delete a reciter's audio.
        Provider<AudioManagerController>.value(
          value: dependencies.audioManager,
        ),
        // Held open for the app's whole life rather than per reader: it owns
        // the HTTP client, the on-disk page cache and every decoded page so
        // far, all of which a reader closed and reopened should find still
        // warm. `.value` rather than `create` for the same reason — it never
        // disposes what it is handed, so the store outlives this tree.
        ChangeNotifierProvider<MushafPageStore>.value(
          value: dependencies.pages,
        ),
        // Drives the first-run "Downloading the Qur'an…" screen and, once
        // every page is cached, lets the app open. `.value` — created in
        // `bootstrap`, not this tree's to dispose.
        ChangeNotifierProvider<MushafDownloadController>.value(
          value: dependencies.mushafDownload,
        ),
        // A `ValueNotifier`, so this is a `ChangeNotifier` like any other
        // here — `.value` for the same reason as `pages` above: it is not
        // this tree's to dispose. The reader's ayah highlight watches this
        // to follow EveryAyah playback; see `AyahHighlightLayer`.
        ChangeNotifierProvider<PlaybackStateRepository>.value(
          value: dependencies.playbackState,
        ),
        // What the reader bar's Play button and the ayah action toolbar's
        // Play button both call — see [AudioDownloadController].
        ChangeNotifierProvider<AudioDownloadController>.value(
          value: dependencies.audioDownloadController,
        ),
        ChangeNotifierProvider(
          create: (_) => BookmarkProvider(
            dependencies.bookmarks,
            initialBookmarks: dependencies.initialBookmarks,
          ),
        ),
        // The tagged-ayahs screen calls this directly for ayah-level reads
        // and writes; TagProvider (below) only tracks the flat tag list, not
        // ayah membership — see its own doc for why.
        Provider<TagRepository>.value(value: dependencies.tags),
        // Read per-page by the reader's highlight layer to render a reader's
        // interlinear word notes — like tag membership, not held reactively.
        Provider<WordNoteRepository>.value(value: dependencies.wordNotes),
        ChangeNotifierProvider(
          create: (_) => TagProvider(
            dependencies.tags,
            initialTags: dependencies.initialTags,
          ),
        ),
        ChangeNotifierProvider(
          create: (_) => ReadingProgressProvider(
            dependencies.readingProgress,
            // A device that has never read a page still needs a page for
            // "continue reading" to mean something; the Mushaf starts at 1.
            initialPage: dependencies.lastReadPage ?? Mushaf.firstPage,
          ),
        ),
        ChangeNotifierProvider(
          create: (_) => ThemeProvider(
            dependencies.settings,
            initialMode: dependencies.initialThemeMode,
          ),
        ),
        ChangeNotifierProvider(
          create: (_) => TranslationProvider(
            dependencies.settings,
            repository: dependencies.translationRepository,
            initialTranslationKey: dependencies.initialTranslationKey,
            initialMode: dependencies.initialReaderMode,
          ),
        ),
        ChangeNotifierProvider(
          create: (_) => ReadingPreferencesProvider(
            dependencies.readingPreferences,
            initialPageType: dependencies.readingPreferences.getPageType(),
            initialShowPageInfo: dependencies.readingPreferences
                .getShowPageInfo(),
            initialDisplayMarkerPopups: dependencies.readingPreferences
                .getDisplayMarkerPopups(),
            initialHighlightBookmarks: dependencies.readingPreferences
                .getHighlightBookmarks(),
            initialVolumeKeyNavigation: dependencies.readingPreferences
                .getVolumeKeyNavigation(),
            initialScrollingMode: dependencies.readingPreferences
                .getScrollingMode(),
          ),
        ),
      ],
      child: Consumer2<ThemeProvider, MushafDownloadController>(
        builder: (context, themeProvider, download, _) {
          // Until every page is on disk the app is nothing but the download
          // screen — the reader is unreachable. The `key` forces the
          // Navigator to rebuild its initial stack the moment the download
          // finishes, swapping the loading route out for the real one.
          final ready = download.isComplete;
          return MaterialApp(
            key: ValueKey(ready),
            title: 'Quran',
            debugShowCheckedModeBanner: false,
            theme: AppTheme.light,
            darkTheme: AppTheme.dark,
            themeMode: themeProvider.themeMode,
            // Flipping to dark mode repaints every colour on screen at once.
            // Easing that over a beat, rather than Material's default snap,
            // keeps the change from reading as a flash while reading.
            themeAnimationDuration: AppMotion.slow,
            themeAnimationCurve: AppMotion.enter,
            // Paints the Mushaf ground behind the navigator, so route
            // transitions reveal paper rather than bare black.
            builder: (context, child) => ColoredBox(
              color: MushafColors.of(context).pageBackground,
              child: child!,
            ),
            // While downloading, one route and no way past it. Once ready:
            // two routes rather than one, when there is somewhere to return
            // to — the index underneath and the reader on top of it. Building
            // the stack here rather than pushing from the index's own
            // initState is what makes the reader the *first* thing painted —
            // pushing after the fact would show the index for a frame and
            // then animate away from it, on every single launch.
            //
            // Back from the reader therefore lands on the index, exactly as
            // it does when the reader is opened by hand.
            onGenerateInitialRoutes: (_) => ready
                ? [
                    MaterialPageRoute<void>(builder: (_) => const HomeScreen()),
                    if (dependencies.lastReadPage case final int page)
                      MaterialPageRoute<void>(
                        builder: (_) => QuranReaderScreen(initialPage: page),
                      ),
                  ]
                : [
                    MaterialPageRoute<void>(
                      builder: (_) => const MushafDownloadScreen(),
                    ),
                  ],
            // Nothing pushes by name — the index builds its routes itself —
            // but one of these has to be given, and this is the honest answer
            // to "what is at the root".
            onGenerateRoute: (_) => MaterialPageRoute<void>(
              builder: (_) =>
                  ready ? const HomeScreen() : const MushafDownloadScreen(),
            ),
          );
        },
      ),
    );
  }
}
