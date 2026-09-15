import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:quran_app/features/audio/data/audio_playback_service.dart';
import 'package:quran_app/features/audio/data/audio_queue.dart';
import 'package:quran_app/features/audio/data/playback_state_repository.dart';
import 'package:quran_app/features/audio/domain/audio_file_naming.dart';
import 'package:quran_app/features/audio/domain/ayah_position.dart';
import 'package:quran_app/features/audio/domain/playback_state.dart';
import 'package:quran_app/features/audio/domain/playback_status.dart';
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

Future<void> pump() => Future<void>.delayed(Duration.zero);

void main() {
  late Directory tempDir;

  setUp(() {
    tempDir = Directory.systemTemp.createTempSync(
      'playback_state_repository_test',
    );
  });

  tearDown(() {
    if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
  });

  final metadata = FakeQuranMetadataRepository([_surah(2, 5), _surah(3, 3)]);

  void writeAyahFile(int surah, int ayah) {
    File(
      '${tempDir.path}/${AudioFileNaming.fileNameFor(surah, ayah, 'mp3')}',
    ).writeAsBytesSync([1]);
  }

  ({
    AudioPlaybackService service,
    FakeAudioPlayerEngine engine,
    PlaybackStateRepository repo,
  })
  build({
    AyahPosition start = const AyahPosition(2, 1),
    AyahPosition end = const AyahPosition(2, 5),
  }) {
    final queue = AudioQueue(
      _reciter,
      start,
      end,
      quranMetadata: metadata,
      audioDirectory: tempDir,
    );
    final engine = FakeAudioPlayerEngine();
    final service = AudioPlaybackService(queue: queue, engine: engine);
    final repo = PlaybackStateRepository(service);
    return (service: service, engine: engine, repo: repo);
  }

  group('initial value', () {
    test(
      'reflects Stopped, no ayah, and the queue\'s reciter before anything plays',
      () {
        final built = build();
        final status = built.repo.value;
        expect(status.state, PlaybackState.stopped);
        expect(status.currentAyah, isNull);
        expect(status.position, Duration.zero);
        expect(status.duration, Duration.zero);
        expect(status.speed, 1.0);
        // Configured for this reciter from construction, unlike
        // PlaybackStatus.initial's placeholder null — see its doc comment.
        expect(status.reciter, _reciter);
      },
    );

    test('PlaybackStatus.initial is Stopped with no ayah and no reciter', () {
      expect(PlaybackStatus.initial.state, PlaybackState.stopped);
      expect(PlaybackStatus.initial.currentAyah, isNull);
      expect(PlaybackStatus.initial.reciter, isNull);
    });
  });

  group('playing', () {
    test('emits the correct ayah, reciter, and Playing state', () async {
      writeAyahFile(2, 1);
      final built = build();

      await built.service.play();

      final status = built.repo.value;
      expect(status.state, PlaybackState.playing);
      expect(status.currentAyah, const AyahPosition(2, 1));
      expect(status.reciter, _reciter);
    });

    test('reflects position ticks from the engine', () async {
      writeAyahFile(2, 1);
      final built = build();
      await built.service.play();

      built.engine.firePosition(const Duration(seconds: 3));
      await pump();

      expect(built.repo.value.position, const Duration(seconds: 3));
    });

    test('reflects the duration reported by the engine on load', () async {
      writeAyahFile(2, 1);
      final built = build();
      built.engine.durationsToReturn = [const Duration(seconds: 42)];

      await built.service.play();

      expect(built.repo.value.duration, const Duration(seconds: 42));
    });
  });

  group('moving to the next ayah', () {
    test('updates the published ayah', () async {
      writeAyahFile(2, 1);
      writeAyahFile(2, 2);
      final built = build();
      await built.service.play();

      await built.service.next();

      expect(built.repo.value.currentAyah, const AyahPosition(2, 2));
      expect(built.repo.value.state, PlaybackState.playing);
    });

    test(
      'updates automatically when the current ayah finishes, with no extra call needed',
      () async {
        writeAyahFile(2, 1);
        writeAyahFile(2, 2);
        final built = build();
        await built.service.play();

        built.engine.fireCompleted();
        await pump();

        expect(built.repo.value.currentAyah, const AyahPosition(2, 2));
      },
    );
  });

  group('pause', () {
    test('updates the state to Paused without changing the ayah', () async {
      writeAyahFile(2, 1);
      final built = build();
      await built.service.play();

      await built.service.pause();

      expect(built.repo.value.state, PlaybackState.paused);
      expect(built.repo.value.currentAyah, const AyahPosition(2, 1));
    });
  });

  group('stop', () {
    test('updates the state to Stopped and resets position/duration', () async {
      writeAyahFile(2, 1);
      final built = build();
      await built.service.play();
      built.engine.firePosition(const Duration(seconds: 2));
      await pump();

      await built.service.stop();

      expect(built.repo.value.state, PlaybackState.stopped);
      expect(built.repo.value.position, Duration.zero);
      expect(built.repo.value.duration, Duration.zero);
    });
  });

  group('speed', () {
    test('changes are exposed on the published status', () async {
      writeAyahFile(2, 1);
      final built = build();
      await built.service.play();

      await built.service.setSpeed(1.5);

      expect(built.repo.value.speed, 1.5);
    });
  });

  group('setAyahRepeatCount', () {
    test('is published on the status and applied to the queue', () async {
      writeAyahFile(2, 1);
      writeAyahFile(2, 2);
      final built = build();

      built.repo.setAyahRepeatCount(2);

      expect(built.repo.value.ayahRepeatCount, 2);
      await built.service.play();
      built.engine.fireCompleted(); // one of two passes consumed.
      await pump();
      expect(built.repo.value.currentAyah, const AyahPosition(2, 1));
      built.engine.fireCompleted();
      await pump();
      expect(built.repo.value.currentAyah, const AyahPosition(2, 2));
    });

    test('accepts PlaybackStateRepository.infiniteAyahRepeat', () {
      final built = build();
      built.repo.setAyahRepeatCount(PlaybackStateRepository.infiniteAyahRepeat);
      expect(
        built.repo.value.ayahRepeatCount,
        PlaybackStateRepository.infiniteAyahRepeat,
      );
    });
  });

  group('decoupling', () {
    test(
      'the UI-facing value never changes identity without a real service change',
      () {
        final built = build();
        final first = built.repo.value;
        // No service activity happened — the repository must not have
        // republished on its own.
        expect(identical(built.repo.value, first), isTrue);
      },
    );
  });
}
