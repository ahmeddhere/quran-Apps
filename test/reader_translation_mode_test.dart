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
      File('assets/quran.db').absolute.path,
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

  /// Opens the index menu and taps a labelled row, the same round trip
  /// every reading-mode control now goes through since none of them are
  /// bar icons any more.
  Future<void> openMenuAndTap(WidgetTester tester, String label) async {
    await tester.tap(find.byTooltip('Index and menu'));
    await tester.pumpAndSettle();
    final row = find.descendant(
      of: find.byType(BottomSheet),
      matching: find.text(label),
    );
    await tester.ensureVisible(row);
    await tester.pumpAndSettle();
    await tester.tap(row);
    await tester.pumpAndSettle();
  }

  testWidgets('the Translation row swaps to the verse list and back to the '
      'same page', (tester) async {
    await pumpReader(tester, initialPage: 3);
    expect(find.byType(PageView), findsOneWidget);
    expect(find.text('page 3'), findsOneWidget);

    await openMenuAndTap(tester, 'Translation');

    expect(find.byType(TranslationView), findsOneWidget);
    expect(find.byType(PageView), findsNothing);

    // The same row toggles it off again — `toggled: translationActive`
    // already shows which way it is currently set, so there is no separate
    // "Show the Mushaf" row to reach for.
    await openMenuAndTap(tester, 'Translation');
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.byType(PageView), findsOneWidget);
    expect(find.textContaining('page 3'), findsOneWidget);
  });

  testWidgets('the mode is persisted and restored on the next open', (
    tester,
  ) async {
    await pumpReader(tester, initialPage: 2);
    await openMenuAndTap(tester, 'Translation');

    expect(
      await SettingsRepositoryImpl(prefs).getReaderMode(),
      ReaderContentMode.translation,
    );

    await pumpReader(
      tester,
      initialPage: 2,
      stored: {'reader_content_mode': 'translation'},
    );
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.byType(TranslationView), findsOneWidget);
  });

  testWidgets('Auto Scroll and Subac controls are hidden in Translation Mode', (
    tester,
  ) async {
    await pumpReader(tester);

    // Both live in the index menu now; Auto Scroll is offered there…
    await tester.tap(find.byTooltip('Index and menu'));
    await tester.pumpAndSettle();
    expect(find.text('Auto Scroll'), findsOneWidget);
    await tester.tapAt(const Offset(200, 60)); // the scrim, above the sheet
    await tester.pumpAndSettle();
    // …and Memorize is offered on the bottom nav.
    expect(find.text('Memorize'), findsWidgets);

    await openMenuAndTap(tester, 'Translation');

    // Translation Mode is a pure reading surface: neither reading mode has
    // anything to offer while it is up, so the menu drops the row and the
    // bottom nav itself is not drawn at all — see `_bottomNav`.
    await tester.tap(find.byTooltip('Index and menu'));
    await tester.pumpAndSettle();
    expect(find.text('Auto Scroll'), findsNothing);
    await tester.tapAt(const Offset(200, 60));
    await tester.pumpAndSettle();
    expect(find.byType(ReaderBottomNav), findsNothing);
  });
}
