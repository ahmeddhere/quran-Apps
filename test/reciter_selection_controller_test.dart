// [ReciterSelectionController] — what the reciter picker calls to switch
// [AudioPlaybackService] onto a newly chosen reciter, over fakes for every
// dependency so no database, network, or audio plugin is involved.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:quran_app/features/audio/data/audio_playback_service.dart';
import 'package:quran_app/features/audio/data/audio_queue.dart';
import 'package:quran_app/features/audio/data/reciter_selection_controller.dart';
import 'package:quran_app/features/audio/domain/ayah_position.dart';
import 'package:quran_app/features/audio/domain/playback_state.dart';
import 'package:quran_app/features/audio/domain/reciter.dart';
import 'package:quran_app/features/quran/domain/surah.dart';
import 'package:quran_app/features/settings/data/app_settings.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/fake_audio_download_repository.dart';
import 'support/fake_audio_player_engine.dart';
import 'support/fake_quran_metadata_repository.dart';
import 'support/fake_reciter_repository.dart';

Surah _surah(int number, int ayahCount) => Surah(
  number: number,
  arabicName: 'surah $number',
  transliteration: 'Surah $number',
  meaning: 'Surah $number',
  ayahCount: ayahCount,
  revelationType: RevelationType.meccan,
  startPage: 1,
);

const _reciterA = Reciter(
  id: 1,
  name: 'Reciter A',
  baseUrl: 'https://everyayah.com/data/Reciter_A_128kbps/',
  isGapless: false,
);

const _reciterB = Reciter(
  id: 2,
  name: 'Reciter B',
  baseUrl: 'https://everyayah.com/data/Reciter_B_128kbps/',
  isGapless: false,
);

void main() {
  late Directory audioRoot;
  final metadata = FakeQuranMetadataRepository([_surah(1, 7), _surah(2, 5)]);

  setUp(() {
    audioRoot = Directory.systemTemp.createTempSync(
      'reciter_selection_controller_test',
    );
  });

  tearDown(() {
    if (audioRoot.existsSync()) audioRoot.deleteSync(recursive: true);
  });

  Future<ReciterSelectionController> buildController({
    Reciter activeReciter = _reciterA,
  }) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final queue = AudioQueue(
      activeReciter,
      const AyahPosition(1, 1),
      const AyahPosition(2, 5),
      quranMetadata: metadata,
      audioDirectory: audioRoot,
    );
    final playback = AudioPlaybackService(
      queue: queue,
      engine: FakeAudioPlayerEngine(),
    );
    final downloads = FakeAudioDownloadRepository();
    await downloads.recordDownloaded(
      reciterId: _reciterB.id,
      fileName: '001001.mp3',
    );

    return ReciterSelectionController(
      reciters: const FakeReciterRepository([_reciterA, _reciterB]),
      downloads: downloads,
      playback: playback,
      appSettings: AppSettings(prefs),
      quranMetadata: metadata,
      audioRoot: audioRoot,
    );
  }

  test(
    'activeReciter reflects the queue playback is currently loaded onto',
    () async {
      final controller = await buildController();
      expect(controller.activeReciter, _reciterA);
    },
  );

  test('allReciters returns the full catalog from the repository', () async {
    final controller = await buildController();
    expect(controller.allReciters, [_reciterA, _reciterB]);
  });

  test('reciterIdsWithDownloads reflects the download repository', () async {
    final controller = await buildController();
    expect(await controller.reciterIdsWithDownloads(), {_reciterB.id});
  });

  test('selecting the already-active reciter is a no-op', () async {
    final controller = await buildController();
    final engine = controller.playback.engine as FakeAudioPlayerEngine;
    final originalQueue = controller.playback.queue;

    await controller.selectReciter(_reciterA);

    expect(controller.playback.queue, same(originalQueue));
    expect(engine.stopCalls, 0);
  });

  test(
    'selecting a different reciter switches the queue and persists the choice',
    () async {
      final controller = await buildController();
      final prefs = controller.appSettings;

      await controller.selectReciter(_reciterB);

      expect(controller.activeReciter, _reciterB);
      expect(prefs.getLastReciterKey(), _reciterB.id.toString());
    },
  );

  test('switching reciter preserves the current playback position', () async {
    final controller = await buildController();
    controller.playback.queue.playAt(2, 3);

    await controller.selectReciter(_reciterB);

    expect(controller.playback.queue.currentSurah, 2);
    expect(controller.playback.queue.currentAyah, 3);
  });

  test(
    'switching reciter while out of bounds starts the new queue over at its own start',
    () async {
      final controller = await buildController();
      controller.playback.queue.playAt(2, 5);
      controller.playback.queue.playNextAyah();
      expect(controller.playback.queue.isOutOfBounds, isTrue);

      await controller.selectReciter(_reciterB);

      expect(controller.playback.queue.currentSurah, 1);
      expect(controller.playback.queue.currentAyah, 1);
    },
  );

  test(
    'switching reciter stops whatever the previous one was playing',
    () async {
      final controller = await buildController();
      final engine = controller.playback.engine as FakeAudioPlayerEngine;

      await controller.selectReciter(_reciterB);

      expect(engine.stopCalls, 1);
    },
  );

  group('keepSessionOpen', () {
    test(
      'a live session goes to preparing at its ayah, never through stopped',
      () async {
        final controller = await buildController();
        final playback = controller.playback;
        playback.beginPreparing(surah: 2, ayah: 3);
        final states = <PlaybackState>[];
        playback.addListener(() => states.add(playback.state));

        await controller.selectReciter(_reciterB, keepSessionOpen: true);

        expect(controller.activeReciter, _reciterB);
        expect(playback.state, PlaybackState.preparing);
        expect(states, isNot(contains(PlaybackState.stopped)));
        expect((playback.currentSurah, playback.currentAyah), (2, 3));
      },
    );

    test('with nothing live, it only switches', () async {
      final controller = await buildController();

      await controller.selectReciter(_reciterB, keepSessionOpen: true);

      expect(controller.activeReciter, _reciterB);
      expect(controller.playback.state, PlaybackState.stopped);
    });
  });
}
