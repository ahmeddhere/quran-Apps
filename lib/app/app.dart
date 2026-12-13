import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/constants/mushaf.dart';
import '../core/theme/app_theme.dart';
import '../core/theme/app_transitions.dart';
import '../core/theme/mushaf_colors.dart';
import '../core/utils/keep_screen_awake.dart';
import '../core/widgets/system_nav_inset.dart';
import '../features/activity/presentation/activity_provider.dart';
import '../features/adkar/presentation/adkar_provider.dart';
import '../features/audio/data/audio_download_controller.dart';
import '../features/audio/data/audio_manager_controller.dart';
import '../features/audio/data/playback_state_repository.dart';
import '../features/audio/data/quran_audio_handler.dart';
import '../features/audio/data/reciter_download_manager.dart';
import '../features/audio/data/reciter_selection_controller.dart';
import '../features/audio/data/tafsir_download_manager.dart';
import '../features/audio/data/tafsir_playback_controller.dart';
import '../features/audio/presentation/widgets/now_playing_top_bar.dart';
import '../features/backup/data/quran_backup_service.dart';
import '../features/bookmarks/presentation/bookmark_provider.dart';
import '../features/hadith/data/hadith_audio_controller.dart';
import '../features/hadith/data/hadith_search_history.dart';
import '../features/hadith/domain/hadith_note_repository.dart';
import '../features/hadith/presentation/hadith_bookmark_provider.dart';
import '../features/hadith/presentation/hadith_provider.dart';
import '../features/hijri_calendar/presentation/hijri_calendar_provider.dart';
import '../features/notes/domain/word_note_repository.dart';
import '../features/onboarding/data/notification_permission.dart';
import '../features/onboarding/presentation/language_step_screen.dart';
import '../features/onboarding/presentation/onboarding_controller.dart';
import '../features/onboarding/presentation/permissions_step_screen.dart';
import '../features/quran/data/mushaf_download_controller.dart';
import '../features/quran/data/mushaf_edition_downloader.dart';
import '../features/quran/data/mushaf_page_store.dart';
import '../features/quran/domain/quran_metadata_repository.dart';
import '../features/quran/presentation/mushaf_download_screen.dart';
import '../features/quran/presentation/quran_reader_screen.dart';
import '../features/reading_progress/presentation/reading_progress_provider.dart';
import '../features/sessions/presentation/reading_session_provider.dart';
import '../features/settings/data/app_settings.dart';
import '../features/settings/data/khatma_reminder_service.dart';
import '../features/settings/presentation/locale_provider.dart';
import '../features/settings/presentation/reading_preferences_provider.dart';
import '../features/settings/presentation/theme_provider.dart';
import '../features/settings/presentation/theme_reveal.dart';
import '../features/tags/domain/hadith_tag_repository.dart';
import '../features/tags/domain/tag_repository.dart';
import '../features/tags/presentation/tag_provider.dart';
import '../features/tasbih/presentation/tasbih_provider.dart';
import '../features/translation/presentation/translation_provider.dart';
import '../l10n/l10n.dart';
import '../l10n/somali_fallback_localizations.dart';
import 'dependencies.dart';
import 'khatma_reminder_coordinator.dart';
import 'prayer_schedule_refresher.dart';

enum _Stage { download, language, permissions, reader }

/// Publishes the app's repositories and providers, then hands off straight
/// to the Mushaf reader — page 1 on a first launch, or the page a returning
/// reader left off on.
class QuranApp extends StatelessWidget {
  final AppDependencies dependencies;

  /// The system media controls over [AppDependencies.playback] — null where
  /// the platform has none (tests, desktop). Only held here to keep its
  /// notification in the interface language; see [BackgroundAudioLocaleBinding].
  final QuranAudioHandler? backgroundAudio;

  /// Overridable so tests can stand in for the system permission prompt.
  final NotificationPermission? notificationPermission;

  const QuranApp({
    super.key,
    required this.dependencies,
    this.backgroundAudio,
    this.notificationPermission,
  });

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
        // The Madani Mushaf's on-request download (the Page Type screen).
        // `.value` for the same reason as the controller above.
        ChangeNotifierProvider<MushafEditionDownloader>.value(
          value: dependencies.mushafEdition,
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
        // What the ayah action sheet's Tafsiir button calls — see
        // [TafsirPlaybackController]. Nullable, and provided even when null, so
        // a build without a user database still resolves it and can say tafsir
        // is unavailable rather than throwing a provider-not-found.
        //
        // ChangeNotifierProvider, not plain Provider: the controller extends
        // ChangeNotifier (so `isActive`/`currentTiming` changes can be
        // listened to), and handing a Listenable to plain Provider is exactly
        // what `Provider.debugCheckInvalidValueType` exists to catch — it
        // would neither rebuild dependents on notifyListeners nor dispose the
        // controller.
        ChangeNotifierProvider<TafsirPlaybackController?>.value(
          value: dependencies.tafsirPlayback,
        ),
        // The Tafsiir downloads screen and its Audio Manager row — see
        // [TafsirDownloadManager]. One per timed sheikh; each lives as long as
        // the app, so a download keeps going when its screen is closed.
        Provider<List<TafsirDownloadManager>>.value(
          value: dependencies.tafsirDownloads,
        ),
        // The Audio Manager's recitation downloads — see
        // [ReciterDownloadManager]. `.value`: it lives as long as the app, so
        // a download keeps going when its screen is closed.
        ChangeNotifierProvider<ReciterDownloadManager>.value(
          value: dependencies.reciterDownloads,
        ),
        // The Hadith reader's audio bar — see [HadithAudioController].
        // App-lifetime, so a hadith keeps playing after its reader closes;
        // nullable for a test that supplied none.
        ChangeNotifierProvider<HadithAudioController?>.value(
          value: dependencies.hadithAudio,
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
        Provider<QuranBackupService?>.value(value: dependencies.backup),
        // Read per-page by the reader's highlight layer to render a reader's
        // interlinear word notes — like tag membership, not held reactively.
        Provider<WordNoteRepository>.value(value: dependencies.wordNotes),
        Provider<HadithNoteRepository>.value(value: dependencies.hadithNotes),
        Provider<HadithTagRepository>.value(value: dependencies.hadithTags),
        ChangeNotifierProvider(
          create: (_) => TagProvider(
            dependencies.tags,
            initialTags: dependencies.initialTags,
          ),
        ),
        ChangeNotifierProvider(
          create: (_) => TasbihProvider(dependencies.tasbih),
        ),
        ChangeNotifierProvider(
          create: (_) => HijriCalendarProvider(dependencies.calendarNotes),
        ),
        // Above everything that records into it: Adkar, Hadith and the
        // Mushaf's page tracking. Not lazy, so its lifecycle observer is in
        // place before the first page is shown.
        ChangeNotifierProvider(
          lazy: false,
          create: (_) => ActivityProvider(dependencies.activity),
        ),
        ChangeNotifierProvider(
          create: (context) => AdkarProvider(
            dependencies.adkar,
            categories: dependencies.initialAdkarCategories,
            onCounted: context.read<ActivityProvider>().adkarCounted,
          ),
        ),
        // Above [HadithProvider], which reads it to keep each book's Hadith
        // session up to date.
        ChangeNotifierProvider(
          create: (_) => ReadingSessionProvider(
            dependencies.readingSessions,
            initialSessions: dependencies.initialReadingSessions,
          ),
        ),
        ChangeNotifierProvider(
          create: (context) => HadithProvider(
            dependencies.hadith,
            books: dependencies.initialHadithBooks,
            progress: dependencies.hadithProgress,
            sessions: context.read<ReadingSessionProvider>(),
            // Unlike the Mushaf's page, this has no stand-in default: a
            // reader who has never opened a hadith has no position to
            // restore, and should get the normal chapter list.
            initialPosition: dependencies.lastHadithPosition,
          ),
        ),
        ChangeNotifierProvider(
          create: (_) => HadithBookmarkProvider(
            dependencies.hadithBookmarks,
            dependencies.hadith,
          ),
        ),
        ChangeNotifierProvider<HadithSearchHistory>.value(
          value: dependencies.hadithSearchHistory,
        ),
        ChangeNotifierProvider(
          create: (context) => ReadingProgressProvider(
            dependencies.readingProgress,
            onPageShown: context.read<ActivityProvider>().quranPageShown,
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
          create: (_) => LocaleProvider(
            dependencies.settings,
            initialLanguage: dependencies.initialLanguage,
          ),
        ),
        // First-launch permission step; the language step needs no state of
        // its own (it is done once LocaleProvider.language is set).
        ChangeNotifierProvider(
          create: (_) => OnboardingController(
            dependencies.appSettings,
            notificationPermission ?? PluginNotificationPermission(),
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
            initialAutoScrollSpeed: dependencies.readingPreferences
                .getAutoScrollSpeed(),
            initialKhatmaNotify: dependencies.readingPreferences
                .getKhatmaNotify(),
          ),
        ),
      ],
      // The one screen-wake holder for the whole app. Above the stage-keyed
      // MaterialApp below, so no first-launch stage swap or route change ever
      // releases it — see its own doc.
      child: KeepScreenAwake(
        child: _ReminderBinding(
          child: ThemeReveal(
            child:
                Consumer4<
                  ThemeProvider,
                  LocaleProvider,
                  MushafDownloadController,
                  OnboardingController
                >(
                  builder: (context, themeProvider, localeProvider, download, onboarding, _) {
                    // First launch, in order: download every page → choose a language
                    // → permissions → the reader. Each step is decided from what is
                    // already saved, so a finished step never comes back. Until every
                    // page is on disk the app is nothing but the download screen. The
                    // `key` forces the Navigator to rebuild its initial stack the
                    // moment the stage changes.
                    final downloaded = download.isComplete;
                    final stage = !downloaded
                        ? _Stage.download
                        : localeProvider.language == null
                        ? _Stage.language
                        : !onboarding.permissionsDone
                        ? _Stage.permissions
                        : _Stage.reader;
                    final ready = stage == _Stage.reader;
                    Widget root() => switch (stage) {
                      _Stage.download => const MushafDownloadScreen(),
                      _Stage.language => const LanguageStepScreen(),
                      _Stage.permissions => const PermissionsStepScreen(),
                      _Stage.reader => QuranReaderScreen(
                        initialPage:
                            dependencies.lastReadPage ?? Mushaf.firstPage,
                      ),
                    };
                    return MaterialApp(
                      key: ValueKey(stage),
                      onGenerateTitle: (context) => context.l10n.appTitle,
                      debugShowCheckedModeBanner: false,
                      // The interface language. It changes the words on screen only —
                      // see `builder` below for why the layout does not follow it.
                      locale: localeProvider.locale,
                      supportedLocales: AppLocalizations.supportedLocales,
                      localizationsDelegates: const [
                        ...AppLocalizations.localizationsDelegates,
                        ...somaliFallbackDelegates,
                      ],
                      localeListResolutionCallback: (locales, _) =>
                          resolveAppLocale(locales),
                      theme: AppTheme.light,
                      darkTheme: AppTheme.dark,
                      themeMode: themeProvider.themeMode,
                      // No cross-fade: [ThemeReveal] spreads the new theme out from
                      // the tap as a circle, and needs it fully in place underneath
                      // from the first frame.
                      themeAnimationDuration: Duration.zero,
                      // What lets a bottom-nav switch read as one fade wherever it
                      // starts from — see [TabSwitcher]. Only once the reader exists:
                      // the download screen has no destinations to switch between,
                      // and an observer may only watch one navigator at a time.
                      // [NowPlayingRoutes] for the same reason: it tracks which
                      // screen is in front, for [NowPlayingFrame].
                      navigatorObservers: ready
                          ? [TabSwitcher.instance, NowPlayingRoutes.instance]
                          : const <NavigatorObserver>[],
                      // Paints the Mushaf ground behind the navigator, so route
                      // transitions reveal paper rather than bare black.
                      //
                      // No Directionality override here: Flutter derives it from the
                      // locale, so choosing Arabic lays the whole app out
                      // right-to-left — the AppBar's back button, search fields,
                      // list rows, the reader's bars — same as any other RTL app.
                      // Somali and English stay left-to-right. The Hadith screens are
                      // right-to-left in every language regardless (see their own
                      // `Directionality`), and the Mushaf's page swipe keeps its own
                      // order (see `_paginatedBody`). [ReaderBottomNav] pins its own
                      // internal layout so it reads the same wherever it appears —
                      // see its doc comment for why.
                      //
                      // [NowPlayingFrame] pins the "now playing" bar above every
                      // screen while audio is playing or paused.
                      //
                      // [SystemNavInset] keeps everything — sheets and dialogs
                      // too — above the system navigation bar.
                      builder: (context, child) => BackgroundAudioLocaleBinding(
                        handler: backgroundAudio,
                        child: SystemNavInset(
                          color: MushafColors.of(context).pageBackground,
                          child: NowPlayingFrame(
                            child: ColoredBox(
                              color: MushafColors.of(context).pageBackground,
                              child: child!,
                            ),
                          ),
                        ),
                      ),
                      // While downloading, one route and no way past it. Once ready,
                      // the reader itself is the app's only route — there is no index
                      // screen underneath it to return to.
                      onGenerateInitialRoutes: (_) => [
                        MaterialPageRoute<void>(builder: (_) => root()),
                      ],
                      // Nothing pushes by name, but one of these has to be given, and
                      // this is the honest answer to "what is at the root".
                      onGenerateRoute: (_) =>
                          MaterialPageRoute<void>(builder: (_) => root()),
                    );
                  },
                ),
          ),
        ),
      ),
    );
  }
}

/// Creates [KhatmaReminderCoordinator] and [PrayerScheduleRefresher] once the
/// providers they read exist, and keeps them alive for as long as this subtree does — which, since
/// [QuranApp] never rebuilds it away, is the app's whole life.
class _ReminderBinding extends StatefulWidget {
  final Widget child;

  const _ReminderBinding({required this.child});

  @override
  State<_ReminderBinding> createState() => _ReminderBindingState();
}

class _ReminderBindingState extends State<_ReminderBinding> {
  late final KhatmaReminderCoordinator _coordinator;
  late final PrayerScheduleRefresher _prayerSchedule;

  @override
  void initState() {
    super.initState();
    _coordinator = KhatmaReminderCoordinator(
      KhatmaReminderService(),
      context.read<ReadingPreferencesProvider>(),
      context.read<ReadingSessionProvider>(),
      context.read<LocaleProvider>(),
    );
    _prayerSchedule = PrayerScheduleRefresher(context.read<LocaleProvider>());
  }

  @override
  void dispose() {
    _coordinator.dispose();
    _prayerSchedule.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
