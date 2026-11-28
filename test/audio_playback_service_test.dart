import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:quran_app/features/audio/data/audio_playback_service.dart';
import 'package:quran_app/features/audio/data/audio_queue.dart';
import 'package:quran_app/features/audio/domain/audio_file_naming.dart';
import 'package:quran_app/features/audio/domain/ayah_position.dart';
import 'package:quran_app/features/audio/domain/playback_speed.dart';
import 'package:quran_app/features/audio/domain/playback_state.dart';
import 'package:quran_app/features/audio/domain/reciter.dart';
import 'package:quran_app/features/quran/domain/surah.dart';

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

const _otherReciter = Reciter(
  id: 2,
  name: 'Other Reciter',
  baseUrl: 'https://everyayah.com/data/Other_Reciter_128kbps/',
  isGapless: false,
);

/// Lets any pending microtasks (the awaits inside
/// [AudioPlaybackService]'s completion handler) run before assertions.
Future<void> pump() => Future<void>.delayed(Duration.zero);

void main() {
  late Directory tempDir;

  setUp(() {
    tempDir = Directory.systemTemp.createTempSync(
      'audio_playback_service_test',
    );
  });

  tearDown(() {
    if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
  });

  final metadata = FakeQuranMetadataRepository([
    _surah(1, 7),
    _surah(2, 5),
    _surah(3, 3),
    _surah(9, 5),
    _surah(114, 6),
  ]);

  void writeAyahFile(int surah, int ayah) {
    File(
      '${tempDir.path}/${AudioFileNaming.fileNameFor(surah, ayah, 'mp3')}',
    ).writeAsBytesSync([1]);
  }

  void writeBismillahFile() {
    File('${tempDir.path}/bismillah.mp3').writeAsBytesSync([1]);
  }

  AudioQueue makeQueue({
    required AyahPosition start,
    required AyahPosition end,
    int ayahRepeatCount = 1,
    int rangeRepeatCount = 1,
  }) => AudioQueue(
    _reciter,
    start,
    end,
    quranMetadata: metadata,
    audioDirectory: tempDir,
    ayahRepeatCount: ayahRepeatCount,
    rangeRepeatCount: rangeRepeatCount,
  );

  group('play', () {
    test(
      'loads the current ayah, starts playing, and publishes its position',
      () async {
        writeAyahFile(2, 1);
        final engine = FakeAudioPlayerEngine();
        final service = AudioPlaybackService(
          queue: makeQueue(start: AyahPosition(2, 1), end: AyahPosition(2, 5)),
          engine: engine,
        );

        await service.play();

        expect(service.state, PlaybackState.playing);
        expect(engine.loadedPaths.single, endsWith('002001.mp3'));
        expect(engine.playCalls, 1);
        expect(service.currentSurah, 2);
        expect(service.currentAyah, 1);
      },
    );

    test(
      'reports missing audio and stays stopped when the file was never downloaded',
      () async {
        final engine = FakeAudioPlayerEngine();
        final service = AudioPlaybackService(
          queue: makeQueue(start: AyahPosition(2, 1), end: AyahPosition(2, 5)),
          engine: engine,
        );

        await service.play();

        expect(service.state, PlaybackState.stopped);
        expect(service.isCurrentAudioMissing, isTrue);
        expect(engine.loadedPaths, isEmpty);
        expect(service.currentSurah, isNull);
      },
    );

    test(
      'playing again from paused resumes the ayah in place, not from the top',
      () async {
        writeAyahFile(2, 1);
        final engine = FakeAudioPlayerEngine();
        final service = AudioPlaybackService(
          queue: makeQueue(start: AyahPosition(2, 1), end: AyahPosition(2, 5)),
          engine: engine,
        );

        await service.play();
        await service.pause();
        await service.play();

        expect(service.state, PlaybackState.playing);
        // Not loaded again: the paused clip simply carries on.
        expect(engine.loadedPaths, hasLength(1));
        expect(engine.playCalls, 2);
        expect(service.currentSurah, 2);
        expect(service.currentAyah, 1);
      },
    );

    test(
      'playing again from paused after the queue moved plays the new position, not the old one',
      () async {
        writeAyahFile(2, 1);
        writeAyahFile(2, 2);
        final engine = FakeAudioPlayerEngine();
        final queue = makeQueue(
          start: AyahPosition(2, 1),
          end: AyahPosition(2, 5),
        );
        final service = AudioPlaybackService(queue: queue, engine: engine);

        await service.play();
        await service.pause();
        queue.playAt(2, 2);
        await service.play();

        expect(service.state, PlaybackState.playing);
        expect(engine.loadedPaths.last, endsWith('002002.mp3'));
        expect(service.currentSurah, 2);
        expect(service.currentAyah, 2);
      },
    );

    test(
      'the old clip finishing while a new ayah prepares does not take over',
      () async {
        writeAyahFile(2, 1);
        writeAyahFile(2, 2);
        final engine = FakeAudioPlayerEngine();
        final queue = makeQueue(
          start: AyahPosition(2, 1),
          end: AyahPosition(3, 3),
        );
        final service = AudioPlaybackService(queue: queue, engine: engine);

        await service.play();
        // A new range picked at 3:1, whose audio is still downloading.
        queue.setRange(AyahPosition(3, 1), AyahPosition(3, 3));
        service.beginPreparing(surah: 3, ayah: 1);
        engine.fireCompleted();
        await pump();

        expect(engine.pauseCalls, 1);
        expect(service.state, PlaybackState.preparing);
        expect(engine.loadedPaths, hasLength(1));
        expect((queue.currentSurah, queue.currentAyah), (3, 1));
        expect((service.currentSurah, service.currentAyah), (3, 1));
      },
    );
  });

  group('automatic continuation', () {
    test(
      'ayah 1 ending automatically plays ayah 2, with no gap for the UI to bridge',
      () async {
        writeAyahFile(2, 1);
        writeAyahFile(2, 2);
        final engine = FakeAudioPlayerEngine();
        final service = AudioPlaybackService(
          queue: makeQueue(start: AyahPosition(2, 1), end: AyahPosition(2, 5)),
          engine: engine,
        );

        await service.play();
        engine.fireCompleted();
        await pump();

        expect(engine.loadedPaths, hasLength(2));
        expect(engine.loadedPaths.last, endsWith('002002.mp3'));
        expect(service.currentAyah, 2);
        expect(service.state, PlaybackState.playing);
      },
    );

    test(
      'playback continues through the whole selected range, then stops',
      () async {
        writeAyahFile(2, 1);
        writeAyahFile(2, 2);
        writeAyahFile(2, 3);
        final engine = FakeAudioPlayerEngine();
        final service = AudioPlaybackService(
          queue: makeQueue(start: AyahPosition(2, 1), end: AyahPosition(2, 3)),
          engine: engine,
        );

        await service.play();
        engine.fireCompleted();
        await pump(); // -> ayah 2
        engine.fireCompleted();
        await pump(); // -> ayah 3
        engine.fireCompleted();
        await pump(); // range exhausted -> stop

        expect(engine.loadedPaths, hasLength(3));
        expect(service.state, PlaybackState.stopped);
        expect(engine.stopCalls, 1);
      },
    );
  });

  group('pause / stop', () {
    test('pause stops playback without moving the queue', () async {
      writeAyahFile(2, 1);
      final engine = FakeAudioPlayerEngine();
      final service = AudioPlaybackService(
        queue: makeQueue(start: AyahPosition(2, 1), end: AyahPosition(2, 5)),
        engine: engine,
      );

      await service.play();
      await service.pause();

      expect(service.state, PlaybackState.paused);
      expect(engine.pauseCalls, 1);
      expect(service.currentAyah, 1);
    });

    test('stop halts the engine and returns to Stopped', () async {
      writeAyahFile(2, 1);
      final engine = FakeAudioPlayerEngine();
      final service = AudioPlaybackService(
        queue: makeQueue(start: AyahPosition(2, 1), end: AyahPosition(2, 5)),
        engine: engine,
      );

      await service.play();
      await service.stop();

      expect(service.state, PlaybackState.stopped);
      expect(engine.stopCalls, 1);
    });

    test('stop while a file is still loading is not followed by it '
        'playing', () async {
      writeAyahFile(2, 1);
      final engine = _SlowLoadEngine();
      final service = AudioPlaybackService(
        queue: makeQueue(start: AyahPosition(2, 1), end: AyahPosition(2, 5)),
        engine: engine,
      );

      final starting = service.play();
      await Future<void>.delayed(Duration.zero);
      expect(service.state, PlaybackState.preparing);
      await service.stop();
      engine.gate.complete();
      await starting;

      expect(service.state, PlaybackState.stopped);
      expect(engine.playCalls, 0);
    });

    test('pause while a file is still loading leaves it paused', () async {
      writeAyahFile(2, 1);
      final engine = _SlowLoadEngine();
      final service = AudioPlaybackService(
        queue: makeQueue(start: AyahPosition(2, 1), end: AyahPosition(2, 5)),
        engine: engine,
      );

      final starting = service.play();
      await Future<void>.delayed(Duration.zero);
      await service.pause();
      engine.gate.complete();
      await starting;

      expect(service.state, PlaybackState.paused);
      expect(engine.playCalls, 0);

      await service.play();
      expect(service.state, PlaybackState.playing);
      expect(engine.playCalls, 1);
    });
  });

  group('next / previous', () {
    test('next moves the queue and starts the new ayah immediately', () async {
      writeAyahFile(2, 1);
      writeAyahFile(2, 2);
      final engine = FakeAudioPlayerEngine();
      final service = AudioPlaybackService(
        queue: makeQueue(start: AyahPosition(2, 1), end: AyahPosition(2, 5)),
        engine: engine,
      );

      await service.play();
      await service.next();

      expect(service.currentAyah, 2);
      expect(service.state, PlaybackState.playing);
      expect(engine.loadedPaths, hasLength(2));
    });

    test('previous moves the queue back and starts that ayah', () async {
      writeAyahFile(2, 1);
      writeAyahFile(2, 2);
      final engine = FakeAudioPlayerEngine();
      final service = AudioPlaybackService(
        queue: makeQueue(start: AyahPosition(2, 1), end: AyahPosition(2, 5)),
        engine: engine,
      );

      await service.play();
      await service.next();
      await service.previous();

      expect(service.currentAyah, 1);
      expect(service.state, PlaybackState.playing);
    });

    test('next reports missing audio without crashing', () async {
      writeAyahFile(2, 1); // ayah 2's file is never written.
      final engine = FakeAudioPlayerEngine();
      final service = AudioPlaybackService(
        queue: makeQueue(start: AyahPosition(2, 1), end: AyahPosition(2, 5)),
        engine: engine,
      );

      await service.play();
      await service.next();

      expect(service.isCurrentAudioMissing, isTrue);
      expect(service.state, PlaybackState.stopped);
    });
  });

  group('seek', () {
    test('delegates straight to the engine', () async {
      writeAyahFile(2, 1);
      final engine = FakeAudioPlayerEngine();
      final service = AudioPlaybackService(
        queue: makeQueue(start: AyahPosition(2, 1), end: AyahPosition(2, 5)),
        engine: engine,
      );

      await service.play();
      await service.seek(const Duration(seconds: 5));

      expect(engine.seekCalls, [const Duration(seconds: 5)]);
    });
  });

  group('setSpeed', () {
    test('supportedPlaybackSpeeds matches the required presets', () {
      expect(supportedPlaybackSpeeds, [0.5, 0.75, 1.0, 1.25, 1.5, 2.0]);
    });

    test(
      'applies immediately and persists across the next file load',
      () async {
        writeAyahFile(2, 1);
        writeAyahFile(2, 2);
        final engine = FakeAudioPlayerEngine();
        final service = AudioPlaybackService(
          queue: makeQueue(start: AyahPosition(2, 1), end: AyahPosition(2, 5)),
          engine: engine,
        );

        await service.play();
        await service.setSpeed(1.5);
        expect(service.speed, 1.5);
        expect(engine.speedCalls.last, 1.5);

        await service.next();
        expect(engine.speedCalls.last, 1.5);
      },
    );

    test(
      'a speed set while stopped is still applied to the first load',
      () async {
        writeAyahFile(2, 1);
        final engine = FakeAudioPlayerEngine();
        final service = AudioPlaybackService(
          queue: makeQueue(start: AyahPosition(2, 1), end: AyahPosition(2, 5)),
          engine: engine,
        );

        await service.setSpeed(0.75);
        await service.play();

        expect(engine.speedCalls, contains(0.75));
      },
    );
  });

  group('Bismillah', () {
    test(
      'plays before a surah-opening ayah, then the ayah itself, automatically',
      () async {
        writeBismillahFile();
        writeAyahFile(2, 1);
        final engine = FakeAudioPlayerEngine();
        final service = AudioPlaybackService(
          queue: makeQueue(start: AyahPosition(2, 1), end: AyahPosition(2, 5)),
          engine: engine,
        );

        await service.play();
        expect(engine.loadedPaths.single, endsWith('bismillah.mp3'));
        // Not published while Bismillah is what's actually playing.
        expect(service.currentSurah, isNull);

        engine.fireCompleted();
        await pump();

        expect(engine.loadedPaths, hasLength(2));
        expect(engine.loadedPaths.last, endsWith('002001.mp3'));
        expect(service.currentSurah, 2);
        expect(service.currentAyah, 1);
        expect(service.state, PlaybackState.playing);
      },
    );

    test(
      'is skipped, with no crash, when it has not been downloaded',
      () async {
        writeAyahFile(2, 1); // Bismillah itself is never written.
        final engine = FakeAudioPlayerEngine();
        final service = AudioPlaybackService(
          queue: makeQueue(start: AyahPosition(2, 1), end: AyahPosition(2, 5)),
          engine: engine,
        );

        await service.play();

        expect(engine.loadedPaths.single, endsWith('002001.mp3'));
        expect(service.currentSurah, 2);
      },
    );

    test('is not replayed when the same ayah repeats', () async {
      writeBismillahFile();
      writeAyahFile(2, 1);
      final engine = FakeAudioPlayerEngine();
      final service = AudioPlaybackService(
        queue: makeQueue(
          start: AyahPosition(2, 1),
          end: AyahPosition(2, 3),
          ayahRepeatCount: 2,
        ),
        engine: engine,
      );

      await service.play(); // Bismillah first.
      engine.fireCompleted();
      await pump(); // -> ayah 2:1, first play.
      engine.fireCompleted();
      await pump(); // ayah repeat -> same ayah again, no Bismillah.

      // Bismillah loaded exactly once, followed by the ayah twice — never a
      // second Bismillah for the repeat pass.
      expect(
        engine.loadedPaths.where((p) => p.endsWith('bismillah.mp3')),
        hasLength(1),
      );
      expect(engine.loadedPaths.last, endsWith('002001.mp3'));
      expect(engine.loadedPaths, hasLength(3));
    });

    test('does not play for Surah 9\'s opener', () async {
      writeAyahFile(9, 1);
      final engine = FakeAudioPlayerEngine();
      final service = AudioPlaybackService(
        queue: makeQueue(start: AyahPosition(9, 1), end: AyahPosition(9, 5)),
        engine: engine,
      );

      await service.play();

      expect(engine.loadedPaths.single, endsWith('009001.mp3'));
    });
  });

  group('offline requirement', () {
    test('every loaded path is local, never a network URL', () async {
      writeAyahFile(2, 1);
      final engine = FakeAudioPlayerEngine();
      final service = AudioPlaybackService(
        queue: makeQueue(start: AyahPosition(2, 1), end: AyahPosition(2, 5)),
        engine: engine,
      );

      await service.play();

      expect(engine.loadedPaths, everyElement(isNot(startsWith('http'))));
      expect(engine.loadedPaths.single, startsWith(tempDir.path));
    });
  });

  group('switchQueue', () {
    test('stops whatever was playing and adopts the new reciter', () async {
      writeAyahFile(2, 1);
      final engine = FakeAudioPlayerEngine();
      final service = AudioPlaybackService(
        queue: makeQueue(start: AyahPosition(2, 1), end: AyahPosition(2, 5)),
        engine: engine,
      );
      await service.play();
      expect(service.state, PlaybackState.playing);

      final otherDir = Directory.systemTemp.createTempSync('other_reciter');
      addTearDown(() {
        if (otherDir.existsSync()) otherDir.deleteSync(recursive: true);
      });
      final newQueue = AudioQueue(
        _otherReciter,
        AyahPosition(2, 1),
        AyahPosition(2, 5),
        quranMetadata: metadata,
        audioDirectory: otherDir,
      );

      await service.switchQueue(newQueue);

      expect(engine.stopCalls, 1);
      expect(service.state, PlaybackState.stopped);
      expect(service.queue.reciter, _otherReciter);
    });

    test(
      'a following play uses the new reciter\'s own audio directory',
      () async {
        final engine = FakeAudioPlayerEngine();
        final service = AudioPlaybackService(
          queue: makeQueue(start: AyahPosition(2, 1), end: AyahPosition(2, 5)),
          engine: engine,
        );

        final otherDir = Directory.systemTemp.createTempSync('other_reciter');
        addTearDown(() {
          if (otherDir.existsSync()) otherDir.deleteSync(recursive: true);
        });
        File(
          '${otherDir.path}/${AudioFileNaming.fileNameFor(2, 1, 'mp3')}',
        ).writeAsBytesSync([1]);

        await service.switchQueue(
          AudioQueue(
            _otherReciter,
            AyahPosition(2, 1),
            AyahPosition(2, 5),
            quranMetadata: metadata,
            audioDirectory: otherDir,
          ),
        );
        await service.play();

        expect(engine.loadedPaths.single, startsWith(otherDir.path));
      },
    );

    test('does not start playing on its own', () async {
      final engine = FakeAudioPlayerEngine();
      final service = AudioPlaybackService(
        queue: makeQueue(start: AyahPosition(2, 1), end: AyahPosition(2, 5)),
        engine: engine,
      );

      await service.switchQueue(
        makeQueue(start: AyahPosition(3, 1), end: AyahPosition(3, 3)),
      );

      expect(service.state, PlaybackState.stopped);
      expect(engine.loadedPaths, isEmpty);
    });
  });
}

/// Holds every [load] open until [gate] completes, so a test can act while a
/// file is still loading.
class _SlowLoadEngine extends FakeAudioPlayerEngine {
  final Completer<void> gate = Completer<void>();

  @override
  Future<Duration?> load(String path) async {
    final duration = await super.load(path);
    await gate.future;
    return duration;
  }
}
