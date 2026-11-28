import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:quran_app/features/audio/data/gapped_download_strategy.dart';
import 'package:quran_app/features/audio/domain/audio_download_repository.dart';
import 'package:quran_app/features/audio/domain/audio_size_estimate.dart';
import 'package:quran_app/features/audio/domain/insufficient_storage_exception.dart';
import 'package:quran_app/features/audio/domain/reciter.dart';
import 'package:quran_app/features/audio/domain/storage_checker.dart';
import 'package:quran_app/features/quran/domain/surah.dart';

import 'support/fake_audio_download_repository.dart';
import 'support/fake_audio_downloader.dart';
import 'support/fake_free_space_provider.dart';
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

void main() {
  late Directory tempDir;

  setUp(() {
    tempDir = Directory.systemTemp.createTempSync('gapped_download_test');
  });

  tearDown(() {
    if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
  });

  final metadata = FakeQuranMetadataRepository([
    _surah(1, 7),
    _surah(2, 5),
    _surah(3, 3),
    _surah(9, 5),
  ]);

  GappedDownloadStrategy strategy({
    required int startSurah,
    required int startAyah,
    required int endSurah,
    required int endAyah,
    required FakeAudioDownloader downloader,
    void Function(int completed, int total)? onProgress,
    StorageChecker? storageChecker,
    AudioDownloadRepository? downloadRegistry,
  }) => GappedDownloadStrategy(
    startSurah: startSurah,
    startAyah: startAyah,
    endSurah: endSurah,
    endAyah: endAyah,
    reciter: _reciter,
    destinationDirectory: tempDir,
    downloader: downloader,
    quranMetadata: metadata,
    onProgress: onProgress,
    storageChecker: storageChecker,
    downloadRegistry: downloadRegistry,
    retryDelay: Duration.zero,
  );

  group('fileCount', () {
    test('counts one file per ayah in a single-surah range', () {
      final s = strategy(
        startSurah: 9,
        startAyah: 1,
        endSurah: 9,
        endAyah: 5,
        downloader: FakeAudioDownloader(),
      );
      // Surah 9 has no Bismillah, so no extra file.
      expect(s.fileCount(), 5);
    });

    test(
      'adds exactly one shared Bismillah file for a normal surah opener',
      () {
        final s = strategy(
          startSurah: 2,
          startAyah: 1,
          endSurah: 2,
          endAyah: 5,
          downloader: FakeAudioDownloader(),
        );
        expect(s.fileCount(), 6);
      },
    );

    test('does not duplicate Bismillah across a multi-surah range', () {
      final s = strategy(
        startSurah: 2,
        startAyah: 1,
        endSurah: 3,
        endAyah: 3,
        downloader: FakeAudioDownloader(),
      );
      // Surah 2 (5 ayahs) + Surah 3 (3 ayahs) + 1 shared Bismillah file.
      expect(s.fileCount(), 9);
    });

    test('Surah 1 needs no extra Bismillah file for its own opener', () {
      final s = strategy(
        startSurah: 1,
        startAyah: 1,
        endSurah: 1,
        endAyah: 7,
        downloader: FakeAudioDownloader(),
      );
      expect(s.fileCount(), 7);
    });
  });

  group('EveryAyah URLs', () {
    test('are generated as reciter.baseUrl + zero-padded SSSAAA.mp3', () async {
      final downloader = FakeAudioDownloader();
      final s = strategy(
        startSurah: 1,
        startAyah: 1,
        endSurah: 1,
        endAyah: 3,
        downloader: downloader,
      );

      expect(await s.downloadFiles(), isTrue);
      expect(downloader.calledUrls, [
        Uri.parse('${_reciter.baseUrl}001001.mp3'),
        Uri.parse('${_reciter.baseUrl}001002.mp3'),
        Uri.parse('${_reciter.baseUrl}001003.mp3'),
      ]);
    });

    test('Bismillah is fetched from Surah 1 Ayah 1\'s URL', () async {
      final downloader = FakeAudioDownloader();
      final s = strategy(
        startSurah: 2,
        startAyah: 1,
        endSurah: 2,
        endAyah: 1,
        downloader: downloader,
      );

      await s.downloadFiles();
      expect(
        downloader.calledUrls,
        contains(Uri.parse('${_reciter.baseUrl}001001.mp3')),
      );
    });
  });

  group('downloadFiles', () {
    test('downloads every missing file', () async {
      final downloader = FakeAudioDownloader();
      final s = strategy(
        startSurah: 9,
        startAyah: 1,
        endSurah: 9,
        endAyah: 3,
        downloader: downloader,
      );

      expect(await s.downloadFiles(), isTrue);
      expect(downloader.calledUrls, hasLength(3));
      for (final name in ['009001.mp3', '009002.mp3', '009003.mp3']) {
        expect(File('${tempDir.path}/$name').existsSync(), isTrue);
      }
    });

    test('skips files that already exist locally', () async {
      File('${tempDir.path}/009001.mp3').writeAsBytesSync([1, 2, 3]);

      final downloader = FakeAudioDownloader();
      final s = strategy(
        startSurah: 9,
        startAyah: 1,
        endSurah: 9,
        endAyah: 3,
        downloader: downloader,
      );

      expect(await s.downloadFiles(), isTrue);
      // Only the two missing files were fetched over the network.
      expect(downloader.calledUrls, [
        Uri.parse('${_reciter.baseUrl}009002.mp3'),
        Uri.parse('${_reciter.baseUrl}009003.mp3'),
      ]);
      // The pre-existing file was left untouched, not re-downloaded.
      expect(File('${tempDir.path}/009001.mp3').readAsBytesSync(), [1, 2, 3]);
    });

    test('a failed required download stops the run and returns false', () async {
      final failingUrl = '${_reciter.baseUrl}009002.mp3';
      final downloader = FakeAudioDownloader(failingUrls: {failingUrl});
      final s = strategy(
        startSurah: 9,
        startAyah: 1,
        endSurah: 9,
        endAyah: 3,
        downloader: downloader,
      );

      expect(await s.downloadFiles(), isFalse);
      // Stopped at the failure: the file before it landed, the one after did not.
      expect(File('${tempDir.path}/009001.mp3').existsSync(), isTrue);
      expect(File('${tempDir.path}/009003.mp3').existsSync(), isFalse);
    });
  });

  group('retrying', () {
    test('a file whose connection drops is fetched again, and the run '
        'completes', () async {
      final flakyUrl = '${_reciter.baseUrl}009002.mp3';
      final downloader = FakeAudioDownloader(flakyUrls: {flakyUrl: 2});
      final s = strategy(
        startSurah: 9,
        startAyah: 1,
        endSurah: 9,
        endAyah: 3,
        downloader: downloader,
      );

      expect(await s.downloadFiles(), isTrue);
      expect(
        downloader.calledUrls.where((u) => u.toString() == flakyUrl),
        hasLength(3),
      );
      expect(File('${tempDir.path}/009003.mp3').existsSync(), isTrue);
    });

    test('a file that keeps failing is tried maxAttempts times, then the run '
        'stops', () async {
      final failingUrl = '${_reciter.baseUrl}009002.mp3';
      final downloader = FakeAudioDownloader(failingUrls: {failingUrl});
      final s = strategy(
        startSurah: 9,
        startAyah: 1,
        endSurah: 9,
        endAyah: 3,
        downloader: downloader,
      );

      expect(await s.downloadFiles(), isFalse);
      expect(
        downloader.calledUrls.where((u) => u.toString() == failingUrl),
        hasLength(s.maxAttempts),
      );
    });
  });

  group('progress', () {
    test('is reported once per required file, ending at fileCount', () async {
      final downloader = FakeAudioDownloader();
      final reported = <(int, int)>[];
      final s = strategy(
        startSurah: 9,
        startAyah: 1,
        endSurah: 9,
        endAyah: 3,
        downloader: downloader,
        onProgress: (completed, total) => reported.add((completed, total)),
      );

      await s.downloadFiles();
      expect(reported, [(1, 3), (2, 3), (3, 3)]);
    });

    test('stops reporting once a download fails', () async {
      final failingUrl = '${_reciter.baseUrl}009002.mp3';
      final downloader = FakeAudioDownloader(failingUrls: {failingUrl});
      final reported = <(int, int)>[];
      final s = strategy(
        startSurah: 9,
        startAyah: 1,
        endSurah: 9,
        endAyah: 3,
        downloader: downloader,
        onProgress: (completed, total) => reported.add((completed, total)),
      );

      await s.downloadFiles();
      expect(reported, [(1, 3)]);
    });
  });

  group('estimatedBytesRequired', () {
    test('counts every required file when nothing is downloaded yet', () {
      final s = strategy(
        startSurah: 9,
        startAyah: 1,
        endSurah: 9,
        endAyah: 5,
        downloader: FakeAudioDownloader(),
      );
      expect(s.estimatedBytesRequired(), 5 * estimatedBytesPerAyahFile);
    });

    test('excludes files already on disk', () {
      File('${tempDir.path}/009001.mp3').writeAsBytesSync([1]);
      File('${tempDir.path}/009002.mp3').writeAsBytesSync([1]);

      final s = strategy(
        startSurah: 9,
        startAyah: 1,
        endSurah: 9,
        endAyah: 5,
        downloader: FakeAudioDownloader(),
      );
      // 5 required, 2 already on disk -> only 3 still needed.
      expect(s.estimatedBytesRequired(), 3 * estimatedBytesPerAyahFile);
    });

    test('is zero once every required file already exists', () {
      for (final name in ['009001.mp3', '009002.mp3']) {
        File('${tempDir.path}/$name').writeAsBytesSync([1]);
      }

      final s = strategy(
        startSurah: 9,
        startAyah: 1,
        endSurah: 9,
        endAyah: 2,
        downloader: FakeAudioDownloader(),
      );
      expect(s.estimatedBytesRequired(), 0);
    });
  });

  group('storage check', () {
    test(
      'a download does not start when there is not enough free space',
      () async {
        final downloader = FakeAudioDownloader();
        final checker = StorageChecker(
          freeSpaceProvider: FakeFreeSpaceProvider(1024),
          path: tempDir.path,
          safetyMarginBytes: 0,
        );
        final s = strategy(
          startSurah: 9,
          startAyah: 1,
          endSurah: 9,
          endAyah: 5,
          downloader: downloader,
          storageChecker: checker,
        );

        await expectLater(
          s.downloadFiles(),
          throwsA(isA<InsufficientStorageException>()),
        );
        // Nothing was fetched, and nothing landed on disk.
        expect(downloader.calledUrls, isEmpty);
        expect(File('${tempDir.path}/009001.mp3').existsSync(), isFalse);
      },
    );

    test(
      'a download proceeds normally when there is enough free space',
      () async {
        final downloader = FakeAudioDownloader();
        final checker = StorageChecker(
          freeSpaceProvider: FakeFreeSpaceProvider(1024 * 1024 * 1024),
          path: tempDir.path,
        );
        final s = strategy(
          startSurah: 9,
          startAyah: 1,
          endSurah: 9,
          endAyah: 3,
          downloader: downloader,
          storageChecker: checker,
        );

        expect(await s.downloadFiles(), isTrue);
        expect(downloader.calledUrls, hasLength(3));
      },
    );

    test('is never checked when nothing is actually missing, even on a '
        'device with almost no free space', () async {
      for (final name in ['009001.mp3', '009002.mp3', '009003.mp3']) {
        File('${tempDir.path}/$name').writeAsBytesSync([1]);
      }

      final downloader = FakeAudioDownloader();
      // Far short of even one file's estimate plus margin — a run that
      // checked space unconditionally would reject this immediately.
      final checker = StorageChecker(
        freeSpaceProvider: FakeFreeSpaceProvider(1),
        path: tempDir.path,
      );
      final s = strategy(
        startSurah: 9,
        startAyah: 1,
        endSurah: 9,
        endAyah: 3,
        downloader: downloader,
        storageChecker: checker,
      );

      expect(await s.downloadFiles(), isTrue);
      expect(downloader.calledUrls, isEmpty);
    });

    test(
      'the storage estimate excludes already-downloaded files, so a run that is mostly done still passes',
      () async {
        // Only one ayah (out of five) is actually still missing.
        for (final name in [
          '009001.mp3',
          '009002.mp3',
          '009003.mp3',
          '009004.mp3',
        ]) {
          File('${tempDir.path}/$name').writeAsBytesSync([1]);
        }

        final downloader = FakeAudioDownloader();
        // Just barely enough for the one remaining file, not for all five.
        final checker = StorageChecker(
          freeSpaceProvider: FakeFreeSpaceProvider(estimatedBytesPerAyahFile),
          path: tempDir.path,
          safetyMarginBytes: 0,
        );
        final s = strategy(
          startSurah: 9,
          startAyah: 1,
          endSurah: 9,
          endAyah: 5,
          downloader: downloader,
          storageChecker: checker,
        );

        expect(await s.downloadFiles(), isTrue);
        expect(downloader.calledUrls, [
          Uri.parse('${_reciter.baseUrl}009005.mp3'),
        ]);
      },
    );
  });

  group('resuming after an interruption', () {
    test(
      'a second run picks up exactly where a failed first run left off',
      () async {
        final failingUrl = '${_reciter.baseUrl}009003.mp3';
        final interrupted = strategy(
          startSurah: 9,
          startAyah: 1,
          endSurah: 9,
          endAyah: 5,
          downloader: FakeAudioDownloader(failingUrls: {failingUrl}),
        );
        expect(await interrupted.downloadFiles(), isFalse);
        expect(File('${tempDir.path}/009001.mp3').existsSync(), isTrue);
        expect(File('${tempDir.path}/009002.mp3').existsSync(), isTrue);
        expect(File('${tempDir.path}/009003.mp3').existsSync(), isFalse);

        // A fresh strategy instance, same directory, no more failures — as if
        // the app were relaunched and the download screen tried again.
        final resumed = strategy(
          startSurah: 9,
          startAyah: 1,
          endSurah: 9,
          endAyah: 5,
          downloader: FakeAudioDownloader(),
        );
        expect(await resumed.downloadFiles(), isTrue);
        for (final name in [
          '009001.mp3',
          '009002.mp3',
          '009003.mp3',
          '009004.mp3',
          '009005.mp3',
        ]) {
          expect(File('${tempDir.path}/$name').existsSync(), isTrue);
        }
      },
    );
  });

  group('download registry', () {
    test('a freshly downloaded file is recorded', () async {
      final registry = FakeAudioDownloadRepository();
      final s = strategy(
        startSurah: 9,
        startAyah: 1,
        endSurah: 9,
        endAyah: 2,
        downloader: FakeAudioDownloader(),
        downloadRegistry: registry,
      );

      expect(await s.downloadFiles(), isTrue);
      final recorded = await registry.downloadedFileNames(
        reciterId: _reciter.id,
        fileNames: ['009001.mp3', '009002.mp3'],
      );
      expect(recorded, {'009001.mp3', '009002.mp3'});
    });

    test('a file already on disk is backfilled into the registry, not '
        'skipped by it', () async {
      // On disk from an earlier run — before this repository existed, or
      // simply from a previous session — but with no record of it yet.
      File('${tempDir.path}/009001.mp3').writeAsBytesSync([1, 2, 3]);

      final downloader = FakeAudioDownloader();
      final registry = FakeAudioDownloadRepository();
      final s = strategy(
        startSurah: 9,
        startAyah: 1,
        endSurah: 9,
        endAyah: 1,
        downloader: downloader,
        downloadRegistry: registry,
      );

      expect(await s.downloadFiles(), isTrue);
      // Not re-fetched — the file on disk is what mattered.
      expect(downloader.calledUrls, isEmpty);
      expect(File('${tempDir.path}/009001.mp3').readAsBytesSync(), [1, 2, 3]);
      // But now on record, so a future caller can query it without a disk
      // read.
      final recorded = await registry.downloadedFileNames(
        reciterId: _reciter.id,
        fileNames: ['009001.mp3'],
      );
      expect(recorded, {'009001.mp3'});
    });

    test('a file a failed download never reached is not recorded', () async {
      final failingUrl = '${_reciter.baseUrl}009002.mp3';
      final registry = FakeAudioDownloadRepository();
      final s = strategy(
        startSurah: 9,
        startAyah: 1,
        endSurah: 9,
        endAyah: 3,
        downloader: FakeAudioDownloader(failingUrls: {failingUrl}),
        downloadRegistry: registry,
      );

      expect(await s.downloadFiles(), isFalse);
      final recorded = await registry.downloadedFileNames(
        reciterId: _reciter.id,
        fileNames: ['009001.mp3', '009002.mp3', '009003.mp3'],
      );
      // Only the ayah ahead of the failure landed and was recorded; the
      // failed one and the one after it, never attempted, were not.
      expect(recorded, {'009001.mp3'});
    });

    test('recording is keyed by reciter, not shared across them', () async {
      const otherReciter = Reciter(
        id: 2,
        name: 'Other Reciter',
        baseUrl: 'https://everyayah.com/data/Other_Reciter_128kbps/',
        isGapless: false,
      );
      final registry = FakeAudioDownloadRepository();

      final s = strategy(
        startSurah: 9,
        startAyah: 1,
        endSurah: 9,
        endAyah: 1,
        downloader: FakeAudioDownloader(),
        downloadRegistry: registry,
      );
      await s.downloadFiles();

      final recordedForOther = await registry.downloadedFileNames(
        reciterId: otherReciter.id,
        fileNames: ['009001.mp3'],
      );
      expect(recordedForOther, isEmpty);
    });

    test(
      'downloadFiles works exactly as before when no registry is given',
      () async {
        final s = strategy(
          startSurah: 9,
          startAyah: 1,
          endSurah: 9,
          endAyah: 2,
          downloader: FakeAudioDownloader(),
        );

        expect(await s.downloadFiles(), isTrue);
        for (final name in ['009001.mp3', '009002.mp3']) {
          expect(File('${tempDir.path}/$name').existsSync(), isTrue);
        }
      },
    );
  });
}
