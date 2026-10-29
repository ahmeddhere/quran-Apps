// Prefetching adjacent pages: opening (or turning to) a page renders every
// page within a 5-page radius of it into MushafPageStore's cache ahead of
// time, so a reader flipping steadily forward or back finds each next leaf
// already decoded instead of watching it render — see
// QuranReaderScreen._prefetchAround.

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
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

/// Records every page [render] is asked for, then behaves exactly like
/// [MushafPageStore.unavailable] — nothing here can actually rasterize under
/// `flutter test` (see that constructor's own doc), which is fine: a
/// prefetch is fire-and-forget from the reader's side regardless of whether
/// it ever resolves.
class _RecordingPageStore extends MushafPageStore {
  _RecordingPageStore() : super.unavailable();

  final List<int> renderRequests = <int>[];

  /// How many times [trimMemory] has been called — see the memory-pressure
  /// group below. `trimMemory` is public on the real store (unlike
  /// `render`/`renderedOrNull`, the two seams every other fake in this suite
  /// goes through), so this can just override and count rather than needing
  /// its own tracking field on the base class.
  int trimMemoryCalls = 0;

  @override
  Future<RenderedMushafPage> render(int pageNumber) {
    renderRequests.add(pageNumber);
    return super.render(pageNumber);
  }

  @override
  void trimMemory() {
    trimMemoryCalls++;
    super.trimMemory();
  }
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
    required _RecordingPageStore store,
    required int initialPage,
  }) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(600, 800);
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
          ChangeNotifierProvider<MushafPageStore>.value(value: store),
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
        child: MaterialApp(
          theme: AppTheme.light,
          darkTheme: AppTheme.dark,
          home: QuranReaderScreen(initialPage: initialPage),
        ),
      ),
    );
    await tester.pump();
    await tester.pump();
  }

  /// The right edge in this RTL reader advances a page; the left edge goes
  /// back — see reader_navigation_test.dart's own version of this tap.
  /// A touch on the edge turns no page; a swipe does. Rightward is the next
  /// page in this right-to-left reader.
  Future<void> swipeToNextPage(WidgetTester tester) async {
    await tester.drag(find.byType(PageView), const Offset(400, 0));
    await tester.pumpAndSettle();
  }

  testWidgets(
    'opening on a page prefetches every page within a 5-page radius of it',
    (tester) async {
      final store = _RecordingPageStore();
      await pumpReader(tester, store: store, initialPage: 250);

      for (final page in [245, 246, 247, 248, 249, 251, 252, 253, 254, 255]) {
        expect(
          store.renderRequests,
          contains(page),
          reason: 'page $page should already have been prefetched',
        );
      }
    },
  );

  testWidgets('turning the page prefetches around the new position too', (
    tester,
  ) async {
    final store = _RecordingPageStore();
    await pumpReader(tester, store: store, initialPage: 250);
    store.renderRequests.clear();

    await swipeToNextPage(tester);
    expect(find.text('page 251'), findsOneWidget);

    // The window has shifted forward by one: 256 is newly in range and
    // should now have been asked for.
    expect(store.renderRequests, contains(256));
  });

  testWidgets(
    'prefetching near the first page never asks for page 0 or below',
    (tester) async {
      final store = _RecordingPageStore();
      await pumpReader(tester, store: store, initialPage: 2);

      expect(store.renderRequests, everyElement(greaterThanOrEqualTo(1)));
    },
  );

  testWidgets(
    'prefetching near the last page never asks past the Mushaf\'s end',
    (tester) async {
      final store = _RecordingPageStore();
      await pumpReader(tester, store: store, initialPage: Mushaf.lastPage);

      expect(
        store.renderRequests,
        everyElement(lessThanOrEqualTo(Mushaf.lastPage)),
      );
    },
  );

  group('memory pressure', () {
    // The platform's own low-memory signal — onTrimMemory/onLowMemory on
    // Android, didReceiveMemoryWarning on iOS — reaches Flutter as a
    // `{'type': 'memoryPressure'}` message on the `flutter/system` channel,
    // which WidgetsBinding turns into a `didHaveMemoryPressure()` call on
    // every registered observer. Sending that same message here is what
    // exercises QuranReaderScreen's real observer registration end to end,
    // rather than calling its override directly.
    Future<void> sendMemoryPressureSignal(WidgetTester tester) async {
      final data = const JSONMessageCodec().encodeMessage({
        'type': 'memoryPressure',
      });
      await tester.binding.defaultBinaryMessenger.handlePlatformMessage(
        'flutter/system',
        data,
        (ByteData? _) {},
      );
    }

    testWidgets('a system memory-pressure signal trims the page store', (
      tester,
    ) async {
      final store = _RecordingPageStore();
      await pumpReader(tester, store: store, initialPage: 250);
      expect(store.trimMemoryCalls, 0);

      await sendMemoryPressureSignal(tester);

      expect(store.trimMemoryCalls, 1);
    });

    testWidgets(
      'trimming under memory pressure does not disturb the reader — the '
      'current page keeps its place and prefetch still works afterwards',
      (tester) async {
        final store = _RecordingPageStore();
        await pumpReader(tester, store: store, initialPage: 250);

        await sendMemoryPressureSignal(tester);
        await tester.pump();

        expect(find.text('page 250'), findsOneWidget);

        store.renderRequests.clear();
        await swipeToNextPage(tester);
        expect(find.text('page 251'), findsOneWidget);
        expect(store.renderRequests, contains(256));
      },
    );
  });
}
