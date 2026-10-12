// Translation Mode in the reader: the index menu's Translation row swaps
// the Mushaf for the verse list and back, the choice is remembered, and it
// is mutually exclusive with Auto Scroll and Subac.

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
import 'package:quran_app/features/quran/presentation/widgets/go_to_page_dialog.dart';
import 'package:quran_app/features/quran/presentation/widgets/reader_bottom_nav.dart';
import 'package:quran_app/features/reading_progress/data/reading_progress_repository_impl.dart';
import 'package:quran_app/features/reading_progress/presentation/reading_progress_provider.dart';
import 'package:quran_app/features/settings/data/app_settings.dart';
import 'package:quran_app/features/settings/data/reading_preferences_repository_impl.dart';
import 'package:quran_app/features/settings/data/settings_repository_impl.dart';
import 'package:quran_app/features/settings/domain/settings_repository.dart';
import 'package:quran_app/features/settings/presentation/reading_preferences_provider.dart';
import 'package:quran_app/features/settings/presentation/theme_provider.dart';
import 'package:quran_app/features/tags/domain/tag_repository.dart';
import 'package:quran_app/features/translation/domain/reader_content_mode.dart';
import 'package:quran_app/features/translation/presentation/translation_provider.dart';
import 'package:quran_app/features/translation/presentation/translation_view.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'support/build_test_audio_download_controller.dart';
import 'support/build_test_playback_state_repository.dart';
import 'support/fake_bookmark_repository.dart';
import 'support/fake_tag_repository.dart';
import 'support/fake_translation_repository.dart';
import 'support/fake_word_note_repository.dart';
import 'support/reader_screen_providers.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Database db;
  late QuranMetadataRepositoryImpl metadata;

  setUpAll(() async {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    db = await databaseFactory.openDatabase(
      File('assets/quran_app.db').absolute.path,
      options: OpenDatabaseOptions(readOnly: true),
    );
    metadata = QuranMetadataRepositoryImpl(QuranDatabaseDataSource(db));
    await metadata.load();
    await metadata.getSurahAyahs(1);
  });

  tearDownAll(() => db.close());

  late SharedPreferences prefs;

  Future<void> pumpReader(
    WidgetTester tester, {
    int initialPage = 1,
    Map<String, Object> stored = const {},
  }) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(800, 1200);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    SharedPreferences.setMockInitialValues(stored);
    prefs = await SharedPreferences.getInstance();
    final service = buildTestAudioPlaybackService(metadata);
    final playback = PlaybackStateRepository(service);
    final initialReaderMode = await SettingsRepositoryImpl(
      prefs,
    ).getReaderMode();

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          Provider<QuranMetadataRepository>.value(value: metadata),
          ...readerScreenProviders(AppSettings(prefs)),
          Provider<TagRepository>.value(value: FakeTagRepository()),
          Provider<WordNoteRepository>.value(value: FakeWordNoteRepository()),
          ChangeNotifierProvider<MushafPageStore>.value(
            value: MushafPageStore.unavailable(),
          ),
          ChangeNotifierProvider<PlaybackStateRepository>.value(
            value: playback,
          ),
          ChangeNotifierProvider<AudioDownloadController>.value(
            value: buildTestAudioDownloadController(
              quranMetadata: metadata,
              playback: service,
              playbackState: playback,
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
          ChangeNotifierProvider<TranslationProvider>(
            create: (_) => TranslationProvider(
              SettingsRepositoryImpl(prefs),
              repository: FakeTranslationRepository(),
              initialMode: initialReaderMode,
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
                initialAutoScrollSpeed: repository.getAutoScrollSpeed(),
              );
            },
          ),
        ],
        child: Consumer<ThemeProvider>(
          builder: (context, theme, _) => MaterialApp(
            themeMode: theme.themeMode,
            theme: AppTheme.light,
            darkTheme: AppTheme.dark,
            home: QuranReaderScreen(
              key: ValueKey('reader-$initialPage-${stored.hashCode}'),
              initialPage: initialPage,
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
  }

  /// Leaves Translation Mode the way the reader offers now: turning to a
  /// Mushaf page — here through the top bar's ⋮ → Go To Page (see
  /// `_navigateToPage`). Translation Mode no longer has a toggle of its own
  /// anywhere in the reader (see `ToolsScreen`); it is only ever entered by
  /// reopening the reader in the mode persisted from an earlier session.
  Future<void> goToPageFromMenu(WidgetTester tester, int page) async {
    await tester.tap(find.byTooltip('More options'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Go To Page'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(GoToPageDialog.pageFieldKey), '$page');
    await tester.tap(find.widgetWithText(FilledButton, 'Go'));
    await tester.pumpAndSettle();
  }

  const storedTranslationMode = {'reader_content_mode': 'translation'};

  /// The floating Auto Scroll button (see `ImmersiveQuickActions`), in
  /// whichever of its two states it is in.
  final autoScrollButton = find.byWidgetPredicate(
    (widget) =>
        widget is Tooltip &&
        (widget.message == 'Auto-scroll' ||
            widget.message == 'Stop auto-scroll'),
  );

  testWidgets('Translation Mode shows the verse list, and turning to a page '
      'returns to the Mushaf on that page', (tester) async {
    await pumpReader(tester, initialPage: 3, stored: storedTranslationMode);
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.byType(TranslationView), findsOneWidget);
    expect(find.byType(PageView), findsNothing);

    await goToPageFromMenu(tester, 3);

    expect(find.byType(TranslationView), findsNothing);
    expect(find.byType(PageView), findsOneWidget);
    expect(find.textContaining('page 3'), findsOneWidget);
  });

  testWidgets('the mode is persisted and restored on the next open', (
    tester,
  ) async {
    // A reader closed in Translation Mode reopens straight into it…
    await pumpReader(tester, initialPage: 2, stored: storedTranslationMode);
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.byType(TranslationView), findsOneWidget);

    // …and leaving it persists the Mushaf as the mode to reopen in.
    await goToPageFromMenu(tester, 2);
    expect(
      await SettingsRepositoryImpl(prefs).getReaderMode(),
      ReaderContentMode.mushaf,
    );
  });

  testWidgets('the Auto Scroll control and the bottom nav are hidden in '
      'Translation Mode', (tester) async {
    await pumpReader(tester);
    await tester.pumpAndSettle();

    // The Mushaf offers Auto Scroll and the bottom nav…
    expect(autoScrollButton.hitTestable(), findsOneWidget);
    expect(find.byType(ReaderBottomNav), findsOneWidget);

    // Closed and reopened in Translation Mode — a fresh tree, so the reader
    // reads the persisted mode the way a restarted app does.
    await tester.pumpWidget(const SizedBox());
    await pumpReader(tester, stored: storedTranslationMode);
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.byType(TranslationView), findsOneWidget);

    // …but Translation Mode is a pure reading surface: Auto Scroll has
    // nothing to offer it, and the bottom nav is not drawn at all — see
    // `_bottomNav`.
    expect(autoScrollButton.hitTestable(), findsNothing);
    expect(find.byType(ReaderBottomNav), findsNothing);
  });
}
