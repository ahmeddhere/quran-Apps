import 'dart:io';

import 'package:audio_service/audio_service.dart' as media;
import 'package:audio_session/audio_session.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_app/features/audio/data/audio_playback_service.dart';
import 'package:quran_app/features/audio/data/audio_queue.dart';
import 'package:quran_app/features/audio/data/playback_state_repository.dart';
import 'package:quran_app/features/audio/data/quran_audio_handler.dart';
import 'package:quran_app/features/audio/domain/audio_file_naming.dart';
import 'package:quran_app/features/audio/domain/ayah_position.dart';
import 'package:quran_app/features/audio/domain/playback_state.dart';
import 'package:quran_app/features/audio/domain/reciter.dart';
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
}
