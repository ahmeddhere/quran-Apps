// AudioDownloadController: what makes "press Play" mean "play, downloading
// the current DownloadAmount range first if it isn't on disk yet" — the
// piece that finally calls GappedDownloadStrategy in response to a play
// action.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:quran_app/features/audio/data/audio_download_controller.dart';
import 'package:quran_app/features/audio/data/audio_playback_service.dart';
import 'package:quran_app/features/audio/data/audio_queue.dart';
import 'package:quran_app/features/audio/data/playback_state_repository.dart';
import 'package:quran_app/features/audio/domain/audio_download_cancelled_exception.dart';
import 'package:quran_app/features/audio/domain/audio_download_failed_exception.dart';
import 'package:quran_app/features/audio/domain/audio_downloader.dart';
import 'package:quran_app/features/audio/domain/audio_file_naming.dart';
import 'package:quran_app/features/audio/domain/ayah_position.dart';
import 'package:quran_app/features/audio/domain/insufficient_storage_exception.dart';
import 'package:quran_app/features/audio/domain/playback_state.dart';
import 'package:quran_app/features/audio/domain/reciter.dart';
import 'package:quran_app/features/quran/domain/surah.dart';
import 'package:quran_app/features/settings/data/app_settings.dart';
import 'package:quran_app/features/settings/domain/download_amount.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/fake_audio_download_repository.dart';
import 'support/fake_audio_downloader.dart';
import 'support/fake_audio_player_engine.dart';
import 'support/fake_free_space_provider.dart';
import 'support/fake_quran_metadata_repository.dart';
import 'support/gated_audio_downloader.dart';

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
  id: 7,
  name: 'Test Reciter',
  baseUrl: 'https://everyayah.com/data/Test_Reciter_128kbps/',
  isGapless: false,
);

void main() {
  late Directory audioRoot;
  final metadata = FakeQuranMetadataRepository([_surah(1, 7), _surah(2, 5)]);

  setUp(() {
    audioRoot = Directory.systemTemp.createTempSync(
      'audio_download_controller_test',
    );
  });

  tearDown(() {
    if (audioRoot.existsSync()) audioRoot.deleteSync(recursive: true);
  });

  Future<
    ({
      AudioDownloadController controller,
      AudioPlaybackService playback,
      FakeAudioDownloader downloader,
      FakeAudioDownloadRepository registry,
      AppSettings appSettings,
    })
  >
  build({
    AudioDownloader? downloader,
    int freeBytes = 1 << 40,
    int startSurah = 1,
    int startAyah = 1,
  }) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final appSettings = AppSettings(prefs);
    // The fake metadata below carries no page/Juz' fixtures — only surahs
    // — so every test here uses `DownloadAmount.surahs` (the default,
    // `page`, would otherwise hit `DownloadRange`'s own page lookup, which
    // is exercised with real fixtures in download_range_test.dart, not
    // re-tested here).
    await appSettings.setDownloadAmount(DownloadAmount.surahs);
    final queue = AudioQueue(
      _reciter,
      const AyahPosition(1, 1),
      const AyahPosition(2, 5),
      quranMetadata: metadata,
      audioDirectory: audioRoot,
    );
    if (startSurah != 1 || startAyah != 1) queue.playAt(startSurah, startAyah);
    final playback = AudioPlaybackService(
      queue: queue,
      engine: FakeAudioPlayerEngine(),
    );
    final fakeDownloader = downloader is FakeAudioDownloader
        ? downloader
        : FakeAudioDownloader();
    final registry = FakeAudioDownloadRepository();
    final controller = AudioDownloadController(
      playback: playback,
      playbackState: PlaybackStateRepository(playback),
      appSettings: appSettings,
      quranMetadata: metadata,
      downloader: downloader ?? fakeDownloader,
      freeSpaceProvider: FakeFreeSpaceProvider(freeBytes),
      downloadRegistry: registry,
    );
    return (
      controller: controller,
      playback: playback,
      downloader: fakeDownloader,
      registry: registry,
      appSettings: appSettings,
    );
  }

  String fileFor(int surah, int ayah) =>
      AudioFileNaming.fileNameFor(surah, ayah, 'mp3');

  void writeFile(String name) =>
      File('${audioRoot.path}/$name').writeAsBytesSync([1]);

  group('togglePlayPause', () {
    test(
      'plays immediately without downloading when the audio already exists',
      () async {
        final env = await build();
        // Download Amount is Surahs (see `build`), so the whole of surah 1 —
        // all 7 ayahs — has to already be on disk for nothing to be missing.
        for (var ayah = 1; ayah <= 7; ayah++) {
          writeFile(fileFor(1, ayah));
        }

        await env.controller.togglePlayPause();

        expect(env.downloader.calledUrls, isEmpty);
        expect(env.playback.state, PlaybackState.playing);
        expect(env.controller.progress, isNull);
      },
    );

    test('downloads whatever is missing, then plays it', () async {
      final env = await build();
      expect(File('${audioRoot.path}/${fileFor(1, 1)}').existsSync(), isFalse);

      await env.controller.togglePlayPause();

      expect(env.downloader.calledUrls, isNotEmpty);
      expect(File('${audioRoot.path}/${fileFor(1, 1)}').existsSync(), isTrue);
      expect(env.playback.state, PlaybackState.playing);
    });

    test('records every downloaded file in the registry', () async {
      final env = await build();

      await env.controller.togglePlayPause();

      final recorded = await env.registry.downloadedFileNames(
        reciterId: _reciter.id,
        fileNames: [fileFor(1, 1)],
      );
      expect(recorded, {fileFor(1, 1)});
    });

    test(
      'publishes progress scoped to the active reciter while downloading, then clears it',
      () async {
        final env = await build();
        final snapshots = <String>[];
        env.controller.addListener(() {
          final progress = env.controller.progress;
          snapshots.add(
            progress == null
                ? 'null'
                : '${progress.reciterId}:${progress.completed}/${progress.total}',
          );
        });

        await env.controller.togglePlayPause();

        expect(snapshots, isNotEmpty);
        expect(snapshots.last, 'null');
        expect(
          snapshots.sublist(0, snapshots.length - 1),
          everyElement(startsWith('${_reciter.id}:')),
        );
        expect(env.controller.progress, isNull);
      },
    );

    test(
      'pausing an already-playing session never touches the downloader',
      () async {
        final env = await build();
        writeFile(fileFor(1, 1));
        await env.controller.togglePlayPause();
        expect(env.playback.state, PlaybackState.playing);
        final callsSoFar = env.downloader.calledUrls.length;

        await env.controller.togglePlayPause();

        expect(env.playback.state, PlaybackState.paused);
        expect(env.downloader.calledUrls.length, callsSoFar);
      },
    );

    test(
      'reads the Download Amount setting: Surahs downloads the whole current surah, nothing from the next',
      () async {
        final env = await build(startSurah: 2);

        await env.controller.togglePlayPause();

        // Surah 2 has 5 ayahs and (being surah 2, not surah 1) needs a shared
        // Bismillah file too.
        expect(env.downloader.calledUrls.length, 6);
        for (var ayah = 1; ayah <= 5; ayah++) {
          expect(
            File('${audioRoot.path}/${fileFor(2, ayah)}').existsSync(),
            isTrue,
          );
        }
        expect(
          File('${audioRoot.path}/${fileFor(1, 1)}').existsSync(),
          isFalse,
        );
        expect(env.playback.state, PlaybackState.playing);
      },
    );

    test('insufficient storage throws and leaves playback stopped', () async {
      final env = await build(freeBytes: 1);

      await expectLater(
        env.controller.togglePlayPause(),
        throwsA(isA<InsufficientStorageException>()),
      );

      expect(env.playback.state, PlaybackState.stopped);
      expect(env.controller.progress, isNull);
    });

    test(
      'a failed download throws AudioDownloadFailedException and leaves playback stopped',
      () async {
        final failingUrl = '${_reciter.baseUrl}${fileFor(1, 1)}';
        final env = await build(
          downloader: FakeAudioDownloader(failingUrls: {failingUrl}),
        );

        await expectLater(
          env.controller.togglePlayPause(),
          throwsA(isA<AudioDownloadFailedException>()),
        );

        expect(env.playback.state, PlaybackState.stopped);
        expect(env.controller.progress, isNull);
      },
    );

    test('a second call while one is already in flight is a no-op', () async {
      final env = await build();
      final gated = GatedAudioDownloader(env.downloader);
      final controller = AudioDownloadController(
        playback: env.playback,
        playbackState: PlaybackStateRepository(env.playback),
        appSettings: env.appSettings,
        quranMetadata: metadata,
        downloader: gated,
        freeSpaceProvider: FakeFreeSpaceProvider(1 << 40),
        downloadRegistry: env.registry,
      );

      final first = controller.togglePlayPause();
      // The first call is now blocked mid-download; a second call must not
      // start a competing run over the same files.
      await controller.togglePlayPause();
      expect(
        env.playback.state,
        PlaybackState.preparing,
        reason: 'the second tap must leave the first run alone',
      );

      gated.release();
      await first;
      expect(env.playback.state, PlaybackState.playing);
    });

    test(
      'cancelDownload before any file starts stops the run and fetches nothing',
      () async {
        final env = await build();

        final run = env.controller.togglePlayPause();
        // The run has already set itself busy by the time this line executes
        // (nothing suspends before that flag is set) — cancelling here lands
        // before the very first file is checked.
        env.controller.cancelDownload();

        await expectLater(run, throwsA(isA<AudioDownloadCancelledException>()));
        expect(env.downloader.calledUrls, isEmpty);
        expect(env.playback.state, PlaybackState.stopped);
        expect(env.controller.progress, isNull);
      },
    );

    test(
      'cancelDownload lets the file already in flight finish, but fetches nothing after it',
      () async {
        final env = await build(startSurah: 2);
        final gated = GatedAudioDownloader(env.downloader);
        final controller = AudioDownloadController(
          playback: env.playback,
          playbackState: PlaybackStateRepository(env.playback),
          appSettings: env.appSettings,
          quranMetadata: metadata,
          downloader: gated,
          freeSpaceProvider: FakeFreeSpaceProvider(1 << 40),
          downloadRegistry: env.registry,
        );

        final run = controller.togglePlayPause();
        // Let the run advance up to (and block on) its first file's download
        // before cancelling, so this exercises "cancelled mid-file" rather
        // than "cancelled before anything started".
        await Future<void>.delayed(Duration.zero);
        controller.cancelDownload();
        gated.release();

        await expectLater(run, throwsA(isA<AudioDownloadCancelledException>()));
        expect(env.downloader.calledUrls.length, 1);
        expect(env.playback.state, PlaybackState.stopped);
        expect(controller.progress, isNull);
      },
    );
  });

  group('playAyah', () {
    test(
      'downloads the target ayah\'s range and jumps straight to it',
      () async {
        final env = await build();

        await env.controller.playAyah(2, 3);

        expect(File('${audioRoot.path}/${fileFor(2, 3)}').existsSync(), isTrue);
        expect(env.playback.currentSurah, 2);
        expect(env.playback.currentAyah, 3);
        expect(env.playback.state, PlaybackState.playing);
      },
    );

    test(
      'downloads its whole Download Amount range, not just the tapped ayah',
      () async {
        // `build` sets Download Amount to Surahs — a long-press Play on one
        // ayah downloads the whole of that Surah around it, the same as
        // `togglePlayPause` does for wherever the queue sits.
        final env = await build();

        await env.controller.playAyah(2, 3);

        for (var ayah = 1; ayah <= 5; ayah++) {
          expect(
            File('${audioRoot.path}/${fileFor(2, ayah)}').existsSync(),
            isTrue,
            reason: 'ayah $ayah',
          );
        }
        expect(env.playback.state, PlaybackState.playing);
      },
    );
  });

  group('switchReciter', () {
    const other = Reciter(
      id: 8,
      name: 'Other Reciter',
      baseUrl: 'https://everyayah.com/data/Other_Reciter_128kbps/',
      isGapless: false,
    );

    Future<void> Function() switchTo(
      AudioPlaybackService playback,
      Directory dir,
    ) =>
        () => playback.switchQueue(
          AudioQueue(
            other,
            const AyahPosition(1, 1),
            const AyahPosition(2, 5),
            quranMetadata: metadata,
            audioDirectory: dir,
          )..playAt(playback.queue.currentSurah, playback.queue.currentAyah),
          keepSessionOpen: true,
        );

    test('a playing session carries on at its ayah in the new voice', () async {
      final env = await build();
      await env.controller.playAyah(2, 3);
      final otherDir = Directory('${audioRoot.path}/other')..createSync();

      await env.controller.switchReciter(switchTo(env.playback, otherDir));

      expect(env.playback.queue.reciter, other);
      expect(env.playback.state, PlaybackState.playing);
      expect((env.playback.currentSurah, env.playback.currentAyah), (2, 3));
      expect(File('${otherDir.path}/${fileFor(2, 3)}').existsSync(), isTrue);
    });

    test('with nothing playing, it only switches', () async {
      final env = await build();
      final otherDir = Directory('${audioRoot.path}/other')..createSync();

      await env.controller.switchReciter(switchTo(env.playback, otherDir));

      expect(env.playback.queue.reciter, other);
      expect(env.playback.state, PlaybackState.stopped);
      expect(otherDir.listSync(), isEmpty);
    });
  });

  group('togglePlayPauseForAyah', () {
    // What the ayah action toolbar's own Play/Pause button calls — the
    // same control `togglePlayPause` is for the reader bar, scoped to one
    // specific ayah instead of "whatever the queue is on."
    test('pauses when the given ayah is the one already playing', () async {
      final env = await build();
      await env.controller.playAyah(1, 1);
      expect(env.playback.state, PlaybackState.playing);

      await env.controller.togglePlayPauseForAyah(1, 1);

      expect(env.playback.state, PlaybackState.paused);
      expect(env.playback.currentSurah, 1);
      expect(env.playback.currentAyah, 1);
    });

    test(
      'resumes in place, without restarting, when the given ayah is the one paused',
      () async {
        final env = await build();
        await env.controller.playAyah(1, 2);
        await env.controller.togglePlayPauseForAyah(1, 2); // pauses
        expect(env.playback.state, PlaybackState.paused);
        final callsSoFar = env.downloader.calledUrls.length;

        await env.controller.togglePlayPauseForAyah(1, 2);

        expect(env.playback.state, PlaybackState.playing);
        expect(env.playback.currentAyah, 2);
        // A resume, not a fresh `playAyah` — nothing more to fetch, since
        // this ayah's own file was already on disk from the first play.
        expect(env.downloader.calledUrls.length, callsSoFar);
      },
    );

    test(
      'starts a different ayah at once, the same as playAyah, when nothing of it is playing yet',
      () async {
        final env = await build();

        await env.controller.togglePlayPauseForAyah(2, 3);

        expect(File('${audioRoot.path}/${fileFor(2, 3)}').existsSync(), isTrue);
        expect(env.playback.currentSurah, 2);
        expect(env.playback.currentAyah, 3);
        expect(env.playback.state, PlaybackState.playing);
      },
    );

    test(
      'starts a different ayah at once even while another one is playing',
      () async {
        final env = await build();
        await env.controller.playAyah(1, 1);
        expect(env.playback.state, PlaybackState.playing);

        await env.controller.togglePlayPauseForAyah(2, 3);

        expect(env.playback.currentSurah, 2);
        expect(env.playback.currentAyah, 3);
        expect(env.playback.state, PlaybackState.playing);
      },
    );
  });
}
