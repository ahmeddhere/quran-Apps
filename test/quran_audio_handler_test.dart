import 'dart:io';

import 'package:audio_service/audio_service.dart' as media;
import 'package:audio_session/audio_session.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:quran_app/features/audio/data/audio_playback_service.dart';
import 'package:quran_app/features/audio/data/audio_queue.dart';
import 'package:quran_app/features/audio/data/playback_state_repository.dart';
import 'package:quran_app/features/audio/data/quran_audio_handler.dart';
import 'package:quran_app/features/audio/domain/audio_file_naming.dart';
import 'package:quran_app/features/audio/domain/ayah_position.dart';
import 'package:quran_app/features/audio/domain/playback_state.dart';
import 'package:quran_app/features/audio/domain/reciter.dart';
import 'package:quran_app/features/hadith/data/hadith_audio_config.dart';
import 'package:quran_app/features/hadith/data/hadith_audio_controller.dart';
import 'package:quran_app/features/hadith/domain/hadith.dart';
import 'package:quran_app/features/hadith/domain/hadith_book.dart';
import 'package:quran_app/features/quran/domain/surah.dart';
import 'package:quran_app/features/settings/data/app_settings.dart';
import 'package:quran_app/features/settings/domain/download_amount.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/build_test_audio_download_controller.dart';
import 'support/fake_audio_player_engine.dart';
import 'support/fake_quran_metadata_repository.dart';

Surah _surah(int number, int ayahCount) => Surah(
  number: number,
  arabicName: 'surah $number',
  transliteration: 'Surah $number',
  meaning: 'Surah $number',
  ayahCount: ayahCount,
  revelationType: RevelationType.meccan,
  startPage: 1,
);

const _reciter = Reciter(
  id: 1,
  name: 'Test Reciter',
  baseUrl: 'https://everyayah.com/data/Test_Reciter_128kbps/',
  isGapless: false,
);

Future<void> settle() async {
  for (var i = 0; i < 10; i++) {
    await Future<void>.delayed(Duration.zero);
  }
}

void main() {
  late Directory audioRoot;
  late FakeAudioPlayerEngine engine;
  late AudioPlaybackService playback;
  late PlaybackStateRepository repo;
  late QuranAudioHandler handler;

  final metadata = FakeQuranMetadataRepository([_surah(1, 7), _surah(2, 5)]);

  setUp(() async {
    audioRoot = Directory.systemTemp.createTempSync('quran_audio_handler_test');
    for (var ayah = 1; ayah <= 5; ayah++) {
      File(
        '${audioRoot.path}/${AudioFileNaming.fileNameFor(2, ayah, 'mp3')}',
      ).writeAsBytesSync([1]);
    }
    SharedPreferences.setMockInitialValues({});
    final appSettings = AppSettings(await SharedPreferences.getInstance());
    await appSettings.setDownloadAmount(DownloadAmount.surahs);

    engine = FakeAudioPlayerEngine()
      ..durationsToReturn = [const Duration(seconds: 30)];
    playback = AudioPlaybackService(
      queue: AudioQueue(
        _reciter,
        const AyahPosition(2, 1),
        const AyahPosition(2, 5),
        quranMetadata: metadata,
        audioDirectory: audioRoot,
      ),
      engine: engine,
    );
    repo = PlaybackStateRepository(playback);
    handler = QuranAudioHandler(
      playbackState: repo,
      downloads: buildTestAudioDownloadController(
        quranMetadata: metadata,
        playback: playback,
        playbackState: repo,
        appSettings: appSettings,
      ),
      metadata: metadata,
    );
  });

  tearDown(() async {
    await handler.close();
    if (audioRoot.existsSync()) audioRoot.deleteSync(recursive: true);
  });

  test('shows no notification before anything has played', () {
    expect(
      handler.playbackState.value.processingState,
      media.AudioProcessingState.idle,
    );
    expect(handler.mediaItem.value, isNull);
  });

  test(
    'play from the notification starts recitation and describes it',
    () async {
      await handler.play();
      await settle();

      expect(playback.state, PlaybackState.playing);
      final state = handler.playbackState.value;
      expect(state.processingState, media.AudioProcessingState.ready);
      expect(state.playing, isTrue);
      expect(state.controls, contains(media.MediaControl.pause));
      expect(state.systemActions, contains(media.MediaAction.seek));

      final item = handler.mediaItem.value!;
      expect(item.title, 'Surah 2, Ayah 1');
      expect(item.artist, 'Test Reciter');
      expect(item.duration, const Duration(seconds: 30));
    },
  );

  test('pause keeps the session up, showing Play', () async {
    await handler.play();
    await settle();
    await handler.pause();
    await settle();

    expect(playback.state, PlaybackState.paused);
    final state = handler.playbackState.value;
    expect(state.processingState, media.AudioProcessingState.ready);
    expect(state.playing, isFalse);
    expect(state.controls, contains(media.MediaControl.play));
  });

  test('next and previous move through the same queue', () async {
    await handler.play();
    await settle();
    await handler.skipToNext();
    await settle();
    expect(handler.mediaItem.value!.title, 'Surah 2, Ayah 2');

    await handler.skipToPrevious();
    await settle();
    expect(handler.mediaItem.value!.title, 'Surah 2, Ayah 1');
  });

  test('a Bismillah is titled as the ayah it opens', () async {
    await handler.play();
    await settle();

    // Surah 2, ayah 1 opens with the Bismillah, which has no ayah of its own:
    // the notification names the ayah it leads into, and the ayah is already
    // published from the moment playback began preparing.
    expect(playback.currentAyah, 1);
    expect(handler.mediaItem.value!.title, 'Surah 2, Ayah 1');
  });

  test('an ayah finishing on its own advances the notification', () async {
    await handler.play();
    await settle();
    engine.fireCompleted(); // the Bismillah
    await settle();
    expect(playback.currentAyah, 1);
    engine.fireCompleted(); // ayah 1
    await settle();

    expect(playback.currentAyah, 2);
    expect(handler.mediaItem.value!.title, 'Surah 2, Ayah 2');
    expect(handler.playbackState.value.playing, isTrue);
  });

  test('stop ends the session and takes the notification down', () async {
    await handler.play();
    await settle();
    await handler.stop();
    await settle();

    expect(playback.state, PlaybackState.stopped);
    expect(
      handler.playbackState.value.processingState,
      media.AudioProcessingState.idle,
    );
  });

  test('seek bar moves the clip and republishes the position', () async {
    await handler.play();
    await settle();
    await handler.seek(const Duration(seconds: 12));
    await settle();

    expect(engine.seekCalls.last, const Duration(seconds: 12));
  });

  test('ordinary position ticks are not pushed to the platform', () async {
    await handler.play();
    await settle();
    final emitted = <media.PlaybackState>[];
    final subscription = handler.playbackState.skip(1).listen(emitted.add);

    // Close to where the notification extrapolates it: nothing to send.
    engine.firePosition(const Duration(milliseconds: 200));
    await settle();
    expect(emitted, isEmpty);

    // Far from it (a seek from the reader's own player): sent.
    engine.firePosition(const Duration(seconds: 20));
    await settle();
    expect(emitted, hasLength(1));
    expect(emitted.single.updatePosition, const Duration(seconds: 20));
    await subscription.cancel();
  });

  test('tafsir is labelled as tafsir, by its own reciter', () async {
    final file = File('${audioRoot.path}/hizb.mp3')..writeAsBytesSync([1]);
    await playback.playSegment(
      path: file.path,
      surah: 2,
      ayah: 3,
      start: const Duration(seconds: 5),
      end: const Duration(seconds: 9),
      onEnded: () {},
      reciterName: 'Tafsir Reciter',
    );
    await settle();

    final item = handler.mediaItem.value!;
    expect(item.title, 'Surah 2, Ayah 3');
    // In the interface language — English here, where it is "Tafsir".
    expect(item.artist, 'Tafsir Reciter (Tafsir)');
    expect(item.album, 'Tafsir');
    expect(item.duration, const Duration(seconds: 4));
  });

  test(
    'swiping the app away ends a paused session but not a playing one',
    () async {
      await handler.play();
      await settle();
      await handler.onTaskRemoved();
      expect(playback.state, PlaybackState.playing);

      await handler.pause();
      await handler.onTaskRemoved();
      await settle();
      expect(playback.state, PlaybackState.stopped);
    },
  );

  test('a call pauses, and its end does not resume', () async {
    await handler.play();
    await settle();

    handler.onInterruption(
      AudioInterruptionEvent(true, AudioInterruptionType.pause),
    );
    await settle();
    expect(playback.state, PlaybackState.paused);

    handler.onInterruption(
      AudioInterruptionEvent(false, AudioInterruptionType.pause),
    );
    await settle();
    expect(playback.state, PlaybackState.paused);
  });

  test('losing audio focus for good pauses too', () async {
    await handler.play();
    await settle();
    handler.onInterruption(
      AudioInterruptionEvent(true, AudioInterruptionType.unknown),
    );
    await settle();
    expect(playback.state, PlaybackState.paused);
  });

  test('a duck is left to the platform', () async {
    await handler.play();
    await settle();
    handler.onInterruption(
      AudioInterruptionEvent(true, AudioInterruptionType.duck),
    );
    await settle();
    expect(playback.state, PlaybackState.playing);
  });

  test('headphones pulled out pause rather than play aloud', () async {
    await handler.play();
    await settle();
    handler.onBecomingNoisy();
    await settle();
    expect(playback.state, PlaybackState.paused);
  });

  group('with a hadith recording', () {
    late Directory hadithCache;
    late FakeAudioPlayerEngine hadithEngine;
    late HadithAudioController hadith;
    late QuranAudioHandler withHadith;

    const book = HadithBook(
      id: 1,
      slug: 'bukhari',
      nameAr: 'صحيح البخاري',
      nameEn: 'Sahih al-Bukhari',
      sortOrder: 1,
    );
    const first = Hadith(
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
    );

    setUp(() async {
      hadithCache = Directory.systemTemp.createTempSync('hadith_handler_test');
      hadithEngine = FakeAudioPlayerEngine()
        ..durationsToReturn = [const Duration(seconds: 90)];
      hadith = HadithAudioController(
        engine: hadithEngine,
        cacheDirectory: hadithCache,
        recitation: repo,
        client: MockClient((_) async => http.Response.bytes([1], 200)),
        config: HadithAudioConfig(
          baseUrl: Uri.parse('https://example.org/Hadith_audio'),
        ),
      );
      // Replaces the plain handler for these tests, so only one publishes.
      await handler.close();
      handler = withHadith = QuranAudioHandler(
        playbackState: repo,
        downloads: buildTestAudioDownloadController(
          quranMetadata: metadata,
          playback: playback,
          playbackState: repo,
          appSettings: AppSettings(await SharedPreferences.getInstance()),
        ),
        metadata: metadata,
        hadith: hadith,
      );
    });

    tearDown(() async {
      await hadith.close();
      if (hadithCache.existsSync()) hadithCache.deleteSync(recursive: true);
    });

    test('the notification describes the hadith and drives it', () async {
      await hadith.play(book, first);
      await settle();

      final item = withHadith.mediaItem.value!;
      expect(item.title, 'Sahih al-Bukhari, hadith 1');
      expect(item.duration, const Duration(seconds: 90));
      final state = withHadith.playbackState.value;
      expect(state.playing, isTrue);
      expect(state.controls, contains(media.MediaControl.pause));
      expect(state.controls, isNot(contains(media.MediaControl.skipToNext)));

      await withHadith.pause();
      expect(hadith.phase, HadithAudioPhase.paused);
      expect(withHadith.playbackState.value.playing, isFalse);

      await withHadith.play();
      expect(hadith.phase, HadithAudioPhase.playing);

      await withHadith.seek(const Duration(seconds: 30));
      expect(hadithEngine.seekCalls.last, const Duration(seconds: 30));

      await withHadith.stop();
      expect(hadith.isActive, isFalse);
      expect(
        withHadith.playbackState.value.processingState,
        media.AudioProcessingState.idle,
      );
    });

    test('a call pauses the hadith, and its end does not resume', () async {
      await hadith.play(book, first);
      withHadith.onInterruption(
        AudioInterruptionEvent(true, AudioInterruptionType.pause),
      );
      await settle();
      expect(hadith.phase, HadithAudioPhase.paused);

      withHadith.onInterruption(
        AudioInterruptionEvent(false, AudioInterruptionType.pause),
      );
      await settle();
      expect(hadith.phase, HadithAudioPhase.paused);
    });

    test(
      'the notification skips a hadith 10 s each way, not recitation',
      () async {
        await hadith.play(book, first);
        await settle();

        await withHadith.fastForward();
        expect(hadith.position, const Duration(seconds: 10));
        await withHadith.rewind();
        expect(hadith.position, Duration.zero);
        expect(playback.state, isNot(PlaybackState.playing));
      },
    );

    test('headphones pulled out pause the hadith', () async {
      await hadith.play(book, first);
      withHadith.onBecomingNoisy();
      await settle();
      expect(hadith.phase, HadithAudioPhase.paused);
    });

    test('starting a hadith pauses recitation', () async {
      await repo.togglePlayPause();
      await settle();
      expect(playback.state, PlaybackState.playing);

      await hadith.play(book, first);
      await settle();
      expect(playback.state, PlaybackState.paused);
      expect(hadith.phase, HadithAudioPhase.playing);
    });

    test(
      'recitation starting makes the hadith give way, keeping its place',
      () async {
        await hadith.play(book, first);
        await repo.togglePlayPause();
        await settle();

        expect(playback.state, PlaybackState.playing);
        expect(hadith.phase, HadithAudioPhase.idle);
        expect(hadithEngine.pauseCalls, 1);
        // Back to recitation's notification.
        expect(withHadith.mediaItem.value!.title, 'Surah 2, Ayah 1');

        // Play on the hadith picks it up where it was, without refetching.
        await hadith.play(book, first);
        expect(hadithEngine.loadedPaths, hasLength(1));
        expect(hadith.phase, HadithAudioPhase.playing);
        expect(playback.state, PlaybackState.paused);
      },
    );
  });
}
