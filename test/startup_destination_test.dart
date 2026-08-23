// Where the app opens, and in which theme.
//
// Two rules, and they hinge on the same fact — whether this device has ever
// read a page:
//
//   * never  -> the index, in light. Nothing has been chosen yet, so nothing
//               is assumed: not a page, and not the phone's own dark chrome.
//   * before -> that page, with the index beneath it, so back is still back.
//
// Exercised through the real QuranApp and the real repositories over mock
// preferences, because the rule lives in how the two are wired together — the
// initial route stack — and not in any one of them.

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_app/app/app.dart';
import 'package:quran_app/app/dependencies.dart';
import 'package:quran_app/features/audio/data/download_manager.dart';
import 'package:quran_app/features/audio/data/everyayah_client.dart';
import 'package:quran_app/features/audio/data/playback_controller.dart';
import 'package:quran_app/features/home/presentation/home_screen.dart';
import 'package:quran_app/features/quran/data/mushaf_page_store.dart';
import 'package:quran_app/features/quran/data/quran_database_data_source.dart';
import 'package:quran_app/features/quran/data/quran_metadata_repository_impl.dart';
import 'package:quran_app/features/quran/presentation/quran_reader_screen.dart';
import 'package:quran_app/features/reading_progress/data/reading_progress_repository_impl.dart';
import 'package:quran_app/features/settings/data/settings_repository_impl.dart';
import 'package:quran_app/features/settings/domain/settings_repository.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'support/fake_audio_repository.dart';
import 'support/fake_bookmark_repository.dart';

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
  });

  tearDownAll(() async => db.close());

  /// Boots the whole app over the preferences a device would have, with the
  /// renderer stood down — nothing here looks at a page's pixels, and
  /// rendering one needs an app support directory `flutter test` cannot give.
  Future<void> pumpApp(
    WidgetTester tester, {
    Map<String, Object> preferences = const {},
  }) async {
    SharedPreferences.setMockInitialValues(preferences);
    final prefs = await SharedPreferences.getInstance();

    final audioRepository = FakeAudioRepository();
    final everyAyahClient = EveryAyahClient();
    final dependencies = await AppDependencies.resolve(
      quranMetadata: metadata,
      pages: MushafPageStore.unavailable(),
      bookmarks: FakeBookmarkRepository(),
      readingProgress: ReadingProgressRepositoryImpl(prefs),
      settings: SettingsRepositoryImpl(prefs),
      audioRepository: audioRepository,
      everyAyahClient: everyAyahClient,
      downloadManager: DownloadManager(
        audioRepository: audioRepository,
        client: everyAyahClient,
        quranMetadata: metadata,
      ),
      playbackController: PlaybackController(
        audioRepository: audioRepository,
        quranMetadata: metadata,
        settings: SettingsRepositoryImpl(prefs),
      ),
    );

    await tester.pumpWidget(QuranApp(dependencies: dependencies));
    await tester.pump();
  }

  group('a device that has never read a page', () {
    testWidgets('opens on the index, not on a Mushaf page', (tester) async {
      await pumpApp(tester);

      expect(find.byType(HomeScreen), findsOneWidget);
      expect(find.byType(QuranReaderScreen), findsNothing);
      // The index's own tabs, so this is the real screen and not a shell.
      expect(find.text('SURAHS'), findsOneWidget);
    });

    testWidgets('opens light, whatever the platform is set to', (tester) async {
      // The platform says dark; a first launch is not the moment to take that
      // as an instruction about how a Mushaf should look.
      tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
      addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);

      await pumpApp(tester);

      final app = tester.widget<MaterialApp>(find.byType(MaterialApp));
      expect(app.themeMode, ThemeMode.light);
      expect(
        Theme.of(tester.element(find.byType(HomeScreen))).brightness,
        Brightness.light,
      );
    });
  });

  group('a device that has read before', () {
    const stored = {ReadingProgressRepositoryImpl.lastReadPageKey: 42};

    testWidgets('opens on the page it left off at', (tester) async {
      await pumpApp(tester, preferences: stored);

      final reader = tester.widget<QuranReaderScreen>(
        find.byType(QuranReaderScreen),
      );
      expect(reader.initialPage, 42);
    });

    testWidgets('leaves the index underneath, so back is still back', (
      tester,
    ) async {
      await pumpApp(tester, preferences: stored);
      expect(find.byType(QuranReaderScreen), findsOneWidget);

      final navigator = tester.state<NavigatorState>(find.byType(Navigator));
      expect(navigator.canPop(), isTrue);

      navigator.pop();
      await tester.pumpAndSettle();

      expect(find.byType(QuranReaderScreen), findsNothing);
      expect(find.byType(HomeScreen), findsOneWidget);
    });

    testWidgets('a stored page outside the Mushaf is not read as progress', (
      tester,
    ) async {
      await pumpApp(
        tester,
        preferences: {ReadingProgressRepositoryImpl.lastReadPageKey: 9999},
      );

      expect(find.byType(QuranReaderScreen), findsNothing);
      expect(find.byType(HomeScreen), findsOneWidget);
    });

    testWidgets('a stored theme still wins over the light default', (
      tester,
    ) async {
      await pumpApp(
        tester,
        preferences: {SettingsRepositoryImpl.themeModeKey: 'dark'},
      );

      final app = tester.widget<MaterialApp>(find.byType(MaterialApp));
      expect(app.themeMode, ThemeMode.dark);
    });
  });

  test('light is what a device with nothing stored gets', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    expect(
      await SettingsRepositoryImpl(prefs).getThemeMode(),
      AppThemeMode.light,
    );
  });

  test('no stored page reads as no progress, not as page one', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    expect(
      await ReadingProgressRepositoryImpl(prefs).getLastReadPage(),
      isNull,
    );
  });
}
