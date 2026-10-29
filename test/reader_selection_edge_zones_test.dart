// While an ayah is selected in the paginated view its floating action
// toolbar sits over the left edge strip — so the edge tap zones (and the
// true-edge gap catchers) stand down for as long as the selection is up, or
// a tap on the toolbar's Play button would turn the page as well. See
// QuranReaderScreen._ayahSelectionActive.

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
import 'package:quran_app/features/quran/domain/page_layout.dart';
import 'package:quran_app/features/quran/domain/quran_metadata_repository.dart';
import 'package:quran_app/features/quran/presentation/quran_reader_screen.dart';
import 'package:quran_app/features/quran/presentation/widgets/mushaf_page_surface.dart';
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
import 'support/build_test_playback_state_repository.dart';
import 'support/fake_bookmark_repository.dart';
import 'support/fake_tag_repository.dart';
import 'support/fake_translation_repository.dart';
import 'support/fake_word_note_repository.dart';
import 'support/reader_screen_providers.dart';

/// A page store that reports one word box spanning the whole page, so a long
/// press anywhere on it lands on an ayah and raises a selection.
class _WholePageWordStore extends MushafPageStore {
  _WholePageWordStore() : super.unavailable();

  static final _layout = PageLayout(
    pageNumber: 1,
    width: 400,
    height: 600,
    wordBboxes: [
      const WordBbox(
        lineNumber: 1,
        suraNumber: 2,
        ayahNumber: 25,
        wordPosition: 1,
        minX: 0,
        maxX: 400,
        minY: 0,
        maxY: 600,
      ),
    ],
  );

  @override
  PageLayout? layoutOf(int pageNumber) => _layout;
}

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

  Future<void> pumpReader(
    WidgetTester tester, {
    required int initialPage,
  }) async {
    // Portrait, so the edge zones are the plain page-turn zones (see
    // reader_landscape_edge_cases_test.dart for the landscape variant).
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(800, 1000);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final playback = buildTestAudioPlaybackService(repository);
    final playbackState = PlaybackStateRepository(playback);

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
            value: _WholePageWordStore(),
          ),
          ChangeNotifierProvider<PlaybackStateRepository>.value(
            value: playbackState,
          ),
          ChangeNotifierProvider<AudioDownloadController>.value(
            value: buildTestAudioDownloadController(
              quranMetadata: repository,
              playback: playback,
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
              final repo = ReadingPreferencesRepositoryImpl(prefs);
              return ReadingPreferencesProvider(
                repo,
                initialPageType: repo.getPageType(),
                initialShowPageInfo: repo.getShowPageInfo(),
                initialDisplayMarkerPopups: repo.getDisplayMarkerPopups(),
                initialHighlightBookmarks: repo.getHighlightBookmarks(),
                initialVolumeKeyNavigation: repo.getVolumeKeyNavigation(),
                initialScrollingMode: repo.getScrollingMode(),
                initialAutoScrollSpeed: repo.getAutoScrollSpeed(),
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
    await tester.pump();
  }

  int currentPage() {
    for (var page = Mushaf.firstPage; page <= Mushaf.lastPage; page++) {
      if (find.text('page $page').evaluate().isNotEmpty) return page;
    }
    fail('no page number found');
  }

  Future<void> selectAnAyah(WidgetTester tester) async {
    await tester.longPressAt(
      tester.getCenter(find.byType(MushafPageSurface).first),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
  }

  testWidgets('the edge tap zones stand down while an ayah is selected', (
    tester,
  ) async {
    await pumpReader(tester, initialPage: 10);

    expect(find.bySemanticsLabel('Previous page'), findsOneWidget);
    expect(find.bySemanticsLabel('Next page'), findsOneWidget);

    await selectAnAyah(tester);

    expect(
      find.bySemanticsLabel('Previous page'),
      findsNothing,
      reason: 'the left edge zone is gone while the toolbar is up',
    );
    expect(find.bySemanticsLabel('Next page'), findsNothing);

    // A tap deep in the left strip — where Play sits — no longer turns the page.
    await tester.tapAt(const Offset(20, 400));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(currentPage(), 10);
  });

  testWidgets('dismissing the selection brings the edge zones back', (
    tester,
  ) async {
    await pumpReader(tester, initialPage: 10);
    await selectAnAyah(tester);
    expect(find.bySemanticsLabel('Previous page'), findsNothing);

    // A plain tap on the page clears the selection.
    await tester.tapAt(tester.getCenter(find.byType(MushafPageSurface).first));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.bySemanticsLabel('Previous page'), findsOneWidget);
    expect(find.bySemanticsLabel('Next page'), findsOneWidget);

    // A touch on the edge still turns no page: only a swipe does.
    await tester.tapAt(const Offset(20, 400));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(currentPage(), 10);
  });
}
