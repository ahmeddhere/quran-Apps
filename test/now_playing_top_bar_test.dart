import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_remix/flutter_remix.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:provider/provider.dart';
import 'package:quran_app/features/audio/data/audio_download_controller.dart';
import 'package:quran_app/features/audio/data/audio_playback_service.dart';
import 'package:quran_app/features/audio/data/audio_queue.dart';
import 'package:quran_app/features/audio/data/playback_state_repository.dart';
import 'package:quran_app/features/audio/data/tafsir_playback_controller.dart';
import 'package:quran_app/features/audio/domain/audio_file_naming.dart';
import 'package:quran_app/features/audio/domain/ayah_position.dart';
import 'package:quran_app/features/audio/domain/playback_state.dart';
import 'package:quran_app/features/audio/domain/reciter.dart';
import 'package:quran_app/features/audio/presentation/widgets/now_playing_top_bar.dart';
import 'package:quran_app/features/hadith/data/hadith_audio_config.dart';
import 'package:quran_app/features/hadith/data/hadith_audio_controller.dart';
import 'package:quran_app/features/hadith/domain/hadith.dart';
import 'package:quran_app/features/hadith/domain/hadith_book.dart';
import 'package:quran_app/features/quran/domain/quran_metadata_repository.dart';
import 'package:quran_app/features/quran/domain/surah.dart';
import 'package:quran_app/features/settings/data/app_settings.dart';
import 'package:quran_app/features/settings/domain/download_amount.dart';
import 'package:quran_app/l10n/l10n.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/build_test_audio_download_controller.dart';
import 'support/fake_audio_player_engine.dart';
import 'support/fake_quran_metadata_repository.dart';

const _reciter = Reciter(
  id: 1,
  name: 'Test Reciter',
  baseUrl: 'https://everyayah.com/data/Test_Reciter_128kbps/',
  isGapless: false,
);

final _metadata = FakeQuranMetadataRepository([
  const Surah(
    number: 2,
    arabicName: 'البقرة',
    transliteration: 'Al-Baqara',
    meaning: 'The Cow',
    ayahCount: 5,
    revelationType: RevelationType.medinan,
    startPage: 2,
  ),
]);

void main() {
  late Directory audioRoot;
  late FakeAudioPlayerEngine engine;
  late AudioPlaybackService playback;
  late PlaybackStateRepository repo;
  late AudioDownloadController downloads;

  setUp(() async {
    NowPlayingRoutes.instance.reset();
    audioRoot = Directory.systemTemp.createTempSync('now_playing_bar_test');
    for (var ayah = 1; ayah <= 5; ayah++) {
      File(
        '${audioRoot.path}/${AudioFileNaming.fileNameFor(2, ayah, 'mp3')}',
      ).writeAsBytesSync([1]);
    }
    SharedPreferences.setMockInitialValues({});
    final appSettings = AppSettings(await SharedPreferences.getInstance());
    await appSettings.setDownloadAmount(DownloadAmount.surahs);
    playback = AudioPlaybackService(
      queue: AudioQueue(
        _reciter,
        const AyahPosition(2, 1),
        const AyahPosition(2, 5),
        quranMetadata: _metadata,
        audioDirectory: audioRoot,
      ),
      engine: engine = FakeAudioPlayerEngine()
        ..durationsToReturn = [const Duration(seconds: 30)],
    );
    repo = PlaybackStateRepository(playback);
    downloads = buildTestAudioDownloadController(
      quranMetadata: _metadata,
      playback: playback,
      playbackState: repo,
      appSettings: appSettings,
    );
  });

  tearDown(() {
    if (audioRoot.existsSync()) audioRoot.deleteSync(recursive: true);
  });

  final navigatorKey = GlobalKey<NavigatorState>();

  /// The app's shape in miniature: a root screen that draws its own player
  /// (the Mushaf reader), and an ordinary screen pushed over it.
  Future<void> pumpApp(
    WidgetTester tester, {
    HadithAudioController? hadith,
  }) async {
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          Provider<QuranMetadataRepository>.value(value: _metadata),
          ChangeNotifierProvider<PlaybackStateRepository>.value(value: repo),
          ChangeNotifierProvider<AudioDownloadController>.value(
            value: downloads,
          ),
          ChangeNotifierProvider<TafsirPlaybackController?>.value(value: null),
          ChangeNotifierProvider<HadithAudioController?>.value(value: hadith),
        ],
        child: MaterialApp(
          navigatorKey: navigatorKey,
          locale: const Locale('en'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          navigatorObservers: [NowPlayingRoutes.instance],
          builder: (context, child) => NowPlayingFrame(child: child!),
          home: const OwnNowPlayingPlayer(
            shown: true,
            child: Scaffold(body: Text('reader')),
          ),
        ),
      ),
    );
    unawaited(
      navigatorKey.currentState!.push(
        MaterialPageRoute<void>(
          builder: (_) => Scaffold(
            appBar: AppBar(title: const Text('Settings')),
            body: const SizedBox.expand(),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> leaveAndReturn(WidgetTester tester) async {
    for (final state in [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.paused,
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(state);
    }
    await tester.pumpAndSettle();
  }

  Future<void> run(WidgetTester tester, Future<void> Function() action) async {
    await tester.runAsync(action);
    await tester.pumpAndSettle();
  }

  final title = find.text('Al-Baqara, Ayah 1');

  testWidgets('nothing played: no bar', (tester) async {
    await pumpApp(tester);
    expect(title, findsNothing);
  });

  testWidgets('playing: the bar shows above the screen and survives leaving '
      'the app', (tester) async {
    await pumpApp(tester);
    await run(tester, playback.play);

    expect(title, findsOneWidget);
    expect(find.byIcon(FlutterRemix.pause_fill), findsOneWidget);
    // Laid out above the app bar, not over it.
    expect(
      tester.getTopLeft(find.byType(AppBar)).dy,
      greaterThanOrEqualTo(tester.getBottomLeft(title).dy),
    );

    await leaveAndReturn(tester);
    expect(playback.state, PlaybackState.playing);
    expect(title, findsOneWidget);

    // The reader has its own player: no second one over it.
    navigatorKey.currentState!.pop();
    await tester.pumpAndSettle();
    expect(title, findsNothing);
  });

  testWidgets('paused: the bar stays, keeps the position, and resumes', (
    tester,
  ) async {
    await pumpApp(tester);
    await run(tester, playback.play);
    await run(
      tester,
      () async => engine.firePosition(const Duration(seconds: 12)),
    );
    await tester.tap(find.byIcon(FlutterRemix.pause_fill));
    await run(tester, () async {});

    expect(playback.state, PlaybackState.paused);
    expect(find.byIcon(FlutterRemix.play_fill), findsOneWidget);

    await leaveAndReturn(tester);
    expect(playback.state, PlaybackState.paused);
    expect(playback.position, const Duration(seconds: 12));
    expect(title, findsOneWidget);

    await tester.tap(find.byIcon(FlutterRemix.play_fill));
    await run(tester, () async {});
    expect(playback.state, PlaybackState.playing);
    // Carried on from where it paused, not restarted from the ayah's top.
    expect(engine.seekCalls, isEmpty);
    expect(engine.loadedPaths, hasLength(1));
    expect(repo.value.currentAyah, const AyahPosition(2, 1));
  });

  testWidgets('stopped: the bar goes and does not come back', (tester) async {
    await pumpApp(tester);
    await run(tester, playback.play);
    await tester.tap(find.byIcon(FlutterRemix.close_line));
    await run(tester, () async {});

    expect(playback.state, PlaybackState.stopped);
    expect(title, findsNothing);

    await leaveAndReturn(tester);
    expect(title, findsNothing);
  });

  testWidgets('a hadith plays on in the background with no bar on top', (
    tester,
  ) async {
    final cache = Directory.systemTemp.createTempSync('now_playing_hadith');
    addTearDown(() => cache.deleteSync(recursive: true));
    final hadith = HadithAudioController(
      engine: FakeAudioPlayerEngine()
        ..durationsToReturn = [const Duration(seconds: 30)],
      cacheDirectory: cache,
      client: MockClient((_) async => http.Response.bytes([1], 200)),
      config: HadithAudioConfig(baseUrl: Uri.parse('https://example.org/h')),
    );
    await pumpApp(tester, hadith: hadith);

    await tester.runAsync(
      () => hadith.play(
        const HadithBook(
          id: 1,
          slug: 'bukhari',
          nameAr: 'صحيح البخاري',
          nameEn: 'Sahih al-Bukhari',
          sortOrder: 1,
        ),
        const Hadith(
          id: 10,
          bookId: 1,
          chapterId: 1,
          hadithNumber: 1,
          reference: 'Sahih al-Bukhari 1',
          inBookReference: null,
          narrator: null,
          arabicText: 'نص',
          translationText: null,
          grade: null,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(hadith.phase, HadithAudioPhase.playing);
    expect(find.byIcon(FlutterRemix.headphone_line), findsNothing);
    expect(find.textContaining('Sahih al-Bukhari'), findsNothing);

    await tester.runAsync(hadith.close);
  });
}
