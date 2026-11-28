// The first-launch order: download every page -> choose a language ->
// notification permission -> the reader. Each step is decided from what is
// already saved, so a finished one never returns.

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_app/app/app.dart';
import 'package:quran_app/app/dependencies.dart';
import 'package:quran_app/features/audio/data/playback_state_repository.dart';
import 'package:quran_app/features/hijri_calendar/data/calendar_note_repository_impl.dart';
import 'package:quran_app/features/onboarding/data/notification_permission.dart';
import 'package:quran_app/features/onboarding/presentation/language_step_screen.dart';
import 'package:quran_app/features/onboarding/presentation/permissions_step_screen.dart';
import 'package:quran_app/features/quran/data/mushaf_download_controller.dart';
import 'package:quran_app/features/quran/data/mushaf_page_store.dart';
import 'package:quran_app/features/quran/data/quran_database_data_source.dart';
import 'package:quran_app/features/quran/data/quran_metadata_repository_impl.dart';
import 'package:quran_app/features/quran/presentation/mushaf_download_screen.dart';
import 'package:quran_app/features/quran/presentation/quran_reader_screen.dart';
import 'package:quran_app/features/reading_progress/data/reading_progress_repository_impl.dart';
import 'package:quran_app/features/settings/data/app_settings.dart';
import 'package:quran_app/features/settings/data/reading_preferences_repository_impl.dart';
import 'package:quran_app/features/settings/data/settings_repository_impl.dart';
import 'package:quran_app/features/tasbih/data/tasbih_repository_impl.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:wakelock_plus/wakelock_plus.dart';
import 'package:wakelock_plus_platform_interface/wakelock_plus_platform_interface.dart';

import 'support/build_test_playback_state_repository.dart';
import 'support/fake_audio_download_repository.dart';
import 'support/fake_audio_downloader.dart';
import 'support/fake_bookmark_repository.dart';
import 'support/fake_free_space_provider.dart';
import 'support/fake_tag_repository.dart';
import 'support/fake_word_note_repository.dart';

class _FakePermission implements NotificationPermission {
  _FakePermission({this.alreadyGranted = false, this.grantOnRequest = true});

  final bool alreadyGranted;
  final bool grantOnRequest;
  int requests = 0;

  @override
  bool get isRelevant => true;

  @override
  Future<bool> isGranted() async => alreadyGranted;

  @override
  Future<bool> request() async {
    requests++;
    return grantOnRequest;
  }
}

/// Stands in for the platform's screen wakelock, recording every request.
class _RecordingWakelock extends WakelockPlusPlatformInterface {
  final List<bool> requests = <bool>[];
  bool held = false;

  @override
  Future<void> toggle({required bool enable}) async {
    requests.add(enable);
    held = enable;
  }

  @override
  Future<bool> get enabled async => held;
}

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
  });

  tearDownAll(() async => db.close());

  late SharedPreferences prefs;

  Future<void> pumpApp(
    WidgetTester tester, {
    Map<String, Object> preferences = const {},
    MushafDownloadController? download,
    required NotificationPermission permission,
  }) async {
    tester.view.physicalSize = const Size(600, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    SharedPreferences.setMockInitialValues(preferences);
    prefs = await SharedPreferences.getInstance();
    final playback = buildTestAudioPlaybackService(metadata);
    final dependencies = await AppDependencies.resolve(
      prefs: prefs,
      quranMetadata: metadata,
      pages: MushafPageStore.unavailable(),
      mushafDownload: download,
      bookmarks: FakeBookmarkRepository(),
      tags: FakeTagRepository(),
      wordNotes: FakeWordNoteRepository(),
      readingProgress: ReadingProgressRepositoryImpl(prefs),
      settings: SettingsRepositoryImpl(prefs),
      tasbih: TasbihRepositoryImpl(prefs),
      calendarNotes: CalendarNoteRepositoryImpl(prefs),
      appSettings: AppSettings(prefs),
      readingPreferences: ReadingPreferencesRepositoryImpl(prefs),
      playback: playback,
      playbackState: PlaybackStateRepository(playback),
      audioDownloader: FakeAudioDownloader(),
      freeSpaceProvider: FakeFreeSpaceProvider(1 << 40),
      audioDownloadRepository: FakeAudioDownloadRepository(),
      audioRoot: Directory.systemTemp,
    );
    await tester.pumpWidget(
      QuranApp(dependencies: dependencies, notificationPermission: permission),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('download -> language -> permissions -> reader, saving each', (
    tester,
  ) async {
    // The Mushaf is still downloading: the app is nothing but that screen.
    final download = MushafDownloadController.preview(
      status: MushafDownloadStatus.downloading,
      downloaded: 100,
    );
    final permission = _FakePermission();
    await pumpApp(tester, download: download, permission: permission);

    expect(find.byType(MushafDownloadScreen), findsOneWidget);

    // It finishes (a controller with nothing behind its store completes when
    // run), and the first-launch steps follow.
    await download.start();
    await tester.pumpAndSettle();
    expect(find.byType(LanguageStepScreen), findsOneWidget);
    expect(find.byType(PermissionsStepScreen), findsNothing);

    // Picking highlights it and previews its wording, but saves nothing yet.
    await tester.tap(find.byKey(const ValueKey('language-so')));
    await tester.pumpAndSettle();
    expect(find.text('Dooro luuqadaada'), findsOneWidget);
    expect(prefs.getString(SettingsRepositoryImpl.appLanguageKey), isNull);

    await tester.tap(find.byKey(const ValueKey('language-continue')));
    await tester.pumpAndSettle();
    expect(prefs.getString(SettingsRepositoryImpl.appLanguageKey), 'so');
    expect(find.byType(PermissionsStepScreen), findsOneWidget);
    // The explanation is in the language just chosen.
    expect(find.text('Ogolow ogeysiisyada'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('permissions-allow')));
    await tester.pumpAndSettle();
    expect(permission.requests, 1);
    expect(find.byType(QuranReaderScreen), findsOneWidget);
    expect(prefs.getBool('onboarding_permissions_done'), isTrue);
  });

  testWidgets('Arabic is previewed right-to-left on the language step', (
    tester,
  ) async {
    await pumpApp(tester, permission: _FakePermission());
    await tester.tap(find.byKey(const ValueKey('language-ar')));
    await tester.pumpAndSettle();
    expect(find.text('اختر لغتك'), findsOneWidget);
    expect(
      Directionality.of(tester.element(find.text('اختر لغتك'))),
      TextDirection.rtl,
    );
  });

  testWidgets('a denied permission explains and still opens the app', (
    tester,
  ) async {
    final permission = _FakePermission(grantOnRequest: false);
    await pumpApp(
      tester,
      preferences: {SettingsRepositoryImpl.appLanguageKey: 'en'},
      permission: permission,
    );
    expect(find.byType(PermissionsStepScreen), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('permissions-allow')));
    await tester.pumpAndSettle();
    expect(find.byType(QuranReaderScreen), findsNothing);
    expect(find.textContaining('No problem'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('permissions-continue')));
    await tester.pumpAndSettle();
    expect(find.byType(QuranReaderScreen), findsOneWidget);
    expect(prefs.getBool('onboarding_permissions_done'), isTrue);
  });

  testWidgets('"Not now" skips the prompt without asking the system', (
    tester,
  ) async {
    final permission = _FakePermission();
    await pumpApp(
      tester,
      preferences: {SettingsRepositoryImpl.appLanguageKey: 'en'},
      permission: permission,
    );
    await tester.tap(find.byKey(const ValueKey('permissions-skip')));
    await tester.pumpAndSettle();
    expect(permission.requests, 0);
    expect(find.byType(QuranReaderScreen), findsOneWidget);
  });

  testWidgets('already-granted notifications skip the permission screen', (
    tester,
  ) async {
    await pumpApp(
      tester,
      preferences: {SettingsRepositoryImpl.appLanguageKey: 'en'},
      permission: _FakePermission(alreadyGranted: true),
    );
    expect(find.byType(QuranReaderScreen), findsOneWidget);
    expect(prefs.getBool('onboarding_permissions_done'), isTrue);
  });

  testWidgets('a finished onboarding is not repeated on the next launch', (
    tester,
  ) async {
    await pumpApp(
      tester,
      preferences: {
        SettingsRepositoryImpl.appLanguageKey: 'ar',
        'onboarding_permissions_done': true,
      },
      permission: _FakePermission(),
    );
    expect(find.byType(LanguageStepScreen), findsNothing);
    expect(find.byType(PermissionsStepScreen), findsNothing);
    expect(find.byType(QuranReaderScreen), findsOneWidget);
  });

  // The bug this guards: each first-launch stage swaps the whole MaterialApp,
  // and the lock used to belong to the download screen alone — so it was
  // released the moment the download finished, and the language and
  // permission steps let the screen sleep. Only ever on a first launch.
  testWidgets('the screen stays awake through every first-launch stage', (
    tester,
  ) async {
    final wakelock = _RecordingWakelock();
    wakelockPlusPlatformInstance = wakelock;
    addTearDown(
      () =>
          wakelockPlusPlatformInstance = WakelockPlusPlatformInterface.instance,
    );

    final download = MushafDownloadController.preview(
      status: MushafDownloadStatus.downloading,
      downloaded: 100,
    );
    await pumpApp(tester, download: download, permission: _FakePermission());
    expect(find.byType(MushafDownloadScreen), findsOneWidget);
    expect(wakelock.held, isTrue, reason: 'held from the first screen');

    await download.start();
    await tester.pumpAndSettle();
    expect(find.byType(LanguageStepScreen), findsOneWidget);
    expect(wakelock.held, isTrue, reason: 'the download finishing');

    await tester.tap(find.byKey(const ValueKey('language-en')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('language-continue')));
    await tester.pumpAndSettle();
    expect(find.byType(PermissionsStepScreen), findsOneWidget);
    expect(wakelock.held, isTrue, reason: 'the language step');

    // The system permission dialog makes the app inactive while it is still
    // on screen.
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    await tester.pumpAndSettle();
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.tap(find.byKey(const ValueKey('permissions-allow')));
    await tester.pumpAndSettle();
    expect(find.byType(QuranReaderScreen), findsOneWidget);

    expect(wakelock.held, isTrue, reason: 'the reader');
    expect(
      wakelock.requests,
      isNot(contains(false)),
      reason: 'never released at any point while the app is open',
    );
  });
}
