import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/constants/mushaf.dart';
import '../core/theme/app_theme.dart';
import '../core/theme/app_tokens.dart';
import '../core/theme/mushaf_colors.dart';
import '../features/audio/data/download_manager.dart';
import '../features/audio/data/everyayah_client.dart';
import '../features/audio/data/playback_controller.dart';
import '../features/audio/presentation/reciter_provider.dart';
import '../features/audio/presentation/widgets/download_progress_banner.dart';
import '../features/audio/presentation/widgets/mini_player_bar.dart';
import '../features/bookmarks/presentation/bookmark_provider.dart';
import '../features/home/presentation/home_screen.dart';
import '../features/quran/data/mushaf_page_store.dart';
import '../features/quran/domain/quran_metadata_repository.dart';
import '../features/quran/presentation/quran_reader_screen.dart';
import '../features/reading_progress/presentation/reading_progress_provider.dart';
import '../features/settings/presentation/theme_provider.dart';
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
        // Held open for the app's whole life rather than per reader: it owns
        // an SQLite handle, a font cache and every page rendered so far, all
        // of which a reader closed and reopened should find still warm.
        // `.value` rather than `create` for the same reason — it never
        // disposes what it is handed, so the store outlives this tree.
        ChangeNotifierProvider<MushafPageStore>.value(
          value: dependencies.pages,
        ),
        ChangeNotifierProvider(
          create: (_) => BookmarkProvider(
            dependencies.bookmarks,
            initialBookmarks: dependencies.initialBookmarks,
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
        Provider<EveryAyahClient>.value(value: dependencies.everyAyahClient),
        // Held open for the app's whole life, like MushafPageStore: a
        // download keeps running while the user navigates away from the
        // reciter sheet, so it cannot be scoped to that sheet's lifetime.
        ChangeNotifierProvider<DownloadManager>.value(
          value: dependencies.downloadManager,
        ),
        ChangeNotifierProvider(
          create: (_) => ReciterProvider(
            dependencies.settings,
            initialReciterKey: dependencies.initialReciterKey,
          ),
        ),
        ChangeNotifierProvider<PlaybackController>.value(
          value: dependencies.playbackController,
        ),
        ChangeNotifierProvider(
          create: (_) => TranslationProvider(
            dependencies.settings,
            initialTranslationKey: dependencies.initialTranslationKey,
          ),
        ),
      ],
      child: Consumer<ThemeProvider>(
        builder: (context, themeProvider, _) => MaterialApp(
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
          // Paints the Mushaf ground behind the navigator, so route transitions
          // reveal paper rather than bare black. The mini player sits below
          // the whole route stack here, once, rather than in every screen's
          // own Scaffold — it is then "app-wide" for free, on the index and
          // in the reader alike, and survives every push and pop between them.
          //
          // Wrapped in its own Overlay: this whole tree sits outside the
          // Navigator that `child` contains (the Navigator is a descendant of
          // it, not an ancestor), so without one, anything under
          // MiniPlayerBar that needs an Overlay ancestor — a Tooltip on one
          // of its icon buttons, triggered by a long press — fails to find
          // one. The Navigator still gets its own nested Overlay for its own
          // routes; each widget binds to whichever is nearest.
          builder: (context, child) => ColoredBox(
            color: MushafColors.of(context).pageBackground,
            child: Overlay(
              initialEntries: [
                OverlayEntry(
                  builder: (context) => Column(
                    children: [
                      Expanded(child: child!),
                      const DownloadProgressBanner(),
                      const MiniPlayerBar(),
                    ],
                  ),
                ),
              ],
            ),
          ),
          // Two routes rather than one, when there is somewhere to return
          // to: the index underneath and the reader on top of it. Building
          // the stack here rather than pushing from the index's own
          // initState is what makes the reader the *first* thing painted —
          // pushing after the fact would show the index for a frame and then
          // animate away from it, on every single launch.
          //
          // Back from the reader therefore lands on the index, exactly as it
          // does when the reader is opened by hand.
          onGenerateInitialRoutes: (_) => [
            MaterialPageRoute<void>(builder: (_) => const HomeScreen()),
            if (dependencies.lastReadPage case final int page)
              MaterialPageRoute<void>(
                builder: (_) => QuranReaderScreen(initialPage: page),
              ),
          ],
          // Nothing pushes by name — the index builds its routes itself — but
          // one of these has to be given, and this is the honest answer to
          // "what is at the root".
          onGenerateRoute: (_) =>
              MaterialPageRoute<void>(builder: (_) => const HomeScreen()),
        ),
      ),
    );
  }
}
