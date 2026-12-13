import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:quran_app/features/audio/data/audio_playback_service.dart';
import 'package:quran_app/features/audio/data/audio_queue.dart';
import 'package:quran_app/features/audio/data/everyayah_reciters.dart';
import 'package:quran_app/features/audio/data/gapless_reciters.dart';
import 'package:quran_app/features/audio/data/gapped_download_strategy.dart';
import 'package:quran_app/features/audio/data/recitation_timing_database_data_source.dart';
import 'package:quran_app/features/audio/data/recitation_timings.dart';
import 'package:quran_app/features/audio/data/reciter_repository_impl.dart';
import 'package:quran_app/features/audio/domain/audio_downloader.dart';
import 'package:quran_app/features/audio/domain/audio_size_estimate.dart';
import 'package:quran_app/features/audio/domain/ayah_position.dart';
import 'package:quran_app/features/audio/domain/playback_state.dart';
import 'package:quran_app/features/audio/domain/reciter.dart';
import 'package:quran_app/features/audio/domain/surah_download_status.dart';
import 'package:quran_app/features/quran/domain/surah.dart';

import 'support/fake_audio_downloader.dart';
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

final _juhany = GaplessReciters.all.first;

/// Al-Juhany as he was before Opus: MP3 only, so surah files can be cut by
/// byte range.
final _juhanyMp3 = Reciter(
  id: _juhany.id,
  name: _juhany.name,
  baseUrl: _juhany.baseUrl,
  isGapless: true,
);

/// Surah 2's three ayahs at 5 s, 9 s and 14 s into `002.mp3`, after a
/// Bismillah that fills its first 5 s; surah 3's first ayah.
final _timings = RecitationTimings.fixed({
  _juhany.id: [
    (surah: 2, ayah: 1, startMs: 5000, endMs: 9000),
    (surah: 2, ayah: 2, startMs: 9000, endMs: 14000),
    (surah: 2, ayah: 3, startMs: 14000, endMs: 20000),
    (surah: 3, ayah: 1, startMs: 4000, endMs: 8000),
  ],
});

Future<void> pump() => Future<void>.delayed(Duration.zero);

/// A server for constant-bitrate (128 kbps) surah files: a 100-byte ID3 tag
/// and an Info frame, so audio starts at byte 527 and a millisecond is 16
/// bytes. Records each range asked for.
/// Hands every file over in two halves, reporting each as it "arrives".
class _ProgressDownloader extends FakeAudioDownloader
    implements ProgressAudioDownloader {
  @override
  Future<Uint8List> downloadWithProgress(
    Uri url,
    void Function(int received, int? total) onBytes,
  ) async {
    onBytes(50, 100);
    onBytes(100, 100);
    return download(url);
  }
}

class _RangeServer extends FakeAudioDownloader implements AudioRangeDownloader {
  final List<String> ranges = [];

  @override
  Future<Uint8List> downloadRange(Uri url, int start, int end) async {
    ranges.add('${url.pathSegments.last} $start-$end');
    if (start == 0) {
      final head = List<int>.filled(end + 1, 0)
        ..setAll(0, [...'ID3'.codeUnits, 4, 0, 0, 0, 0, 0, 100])
        ..setAll(110, [0xFF, 0xFB, 0x90, 0x44])
        ..setAll(110 + 36, 'Info'.codeUnits);
      return Uint8List.fromList(head);
    }
    return Uint8List.fromList(List.filled(end - start + 1, 7));
  }
}

void main() {
  late Directory tempDir;

  setUp(() {
    tempDir = Directory.systemTemp.createTempSync('gapless_recitation_test');
  });

  tearDown(() {
    if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
  });

  final metadata = FakeQuranMetadataRepository([
    _surah(1, 7),
    _surah(2, 3),
    _surah(3, 2),
  ]);

  void writeSurahFile(int surah) => File(
    '${tempDir.path}/${surah.toString().padLeft(3, '0')}.mp3',
  ).writeAsBytesSync([1]);

  AudioQueue makeQueue({required AyahPosition start}) => AudioQueue(
    _juhany,
    start,
    const AyahPosition(3, 2),
    quranMetadata: metadata,
    audioDirectory: tempDir,
    timings: _timings,
  );

  group('catalog', () {
    test('gapless ids never collide with EveryAyah ids', () {
      final everyAyah = {for (final r in EveryAyahReciters.all) r.id};
      for (final reciter in GaplessReciters.all) {
        expect(reciter.isGapless, isTrue);
        expect(everyAyah, isNot(contains(reciter.id)));
        expect(reciter.baseUrl, endsWith('/'));
      }
    });

    test('a gapless reciter is hidden until it has timings', () {
      final none = ReciterRepositoryImpl(
        timings: RecitationTimings.fixed(const {}),
      );
      expect(none.getReciters(), EveryAyahReciters.all);
      expect(none.getReciterById(_juhany.id), isNull);

      final ready = ReciterRepositoryImpl(timings: _timings);
      expect(ready.getReciters(), contains(_juhany));
      expect(ready.getReciters().length, EveryAyahReciters.all.length + 1);
      expect(ready.getReciterById(_juhany.id), _juhany);
      // Still the same default for a device that never chose a reciter.
      expect(ready.resolveActiveReciter(''), EveryAyahReciters.all.first);
      expect(ready.resolveActiveReciter('${_juhany.id}'), _juhany);
    });

    test('Sheikh Sufi leads the list, and everyone else is A-Z', () {
      const span = (surah: 1, ayah: 1, startMs: 0, endMs: 1000);
      final all = ReciterRepositoryImpl(
        timings: RecitationTimings.fixed({
          for (final reciter in GaplessReciters.all) reciter.id: [span],
        }),
      ).getReciters();

      expect(all.first.id, GaplessReciters.sufiId);
      final names = [for (final reciter in all.skip(1)) reciter.name];
      final sorted = [...names]
        ..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
      expect(names, sorted);
      expect(all, containsAll(GaplessReciters.all));
      // A device that never chose a reciter starts on him.
      expect(
        ReciterRepositoryImpl(
          timings: RecitationTimings.fixed({
            GaplessReciters.sufiId: [span],
          }),
        ).resolveActiveReciter('').id,
        GaplessReciters.sufiId,
      );
    });
  });

  test('timing version matches the publish tool for the same rows', () {
    // `python tool/publish_tafsir_timings.py build --kind recitation` on
    // these two rows names the set `ayah_timings.fa468615b24903c5.bin`.
    expect(
      RecitationTimingDatabaseDataSource.fileVersion([
        (surah: 1, ayah: 2, startMs: 6000, endMs: 11000),
        (surah: 1, ayah: 1, startMs: 0, endMs: 6000),
      ]),
      startsWith('fa468615b24903c5'),
    );
  });

  group('download', () {
    test(
      'fetches one surah file per surah in the range, no Bismillah',
      () async {
        final downloader = FakeAudioDownloader();
        final strategy = GappedDownloadStrategy(
          startSurah: 2,
          startAyah: 2,
          endSurah: 3,
          endAyah: 1,
          reciter: _juhany,
          destinationDirectory: tempDir,
          downloader: downloader,
          quranMetadata: metadata,
        );

        expect(strategy.fileCount(), 2);
        expect(
          strategy.estimatedBytesRequired(),
          5 * estimatedBytesPerAyahFile,
        );
        expect(await strategy.downloadFiles(), isTrue);
        // Opus, as he has a full Opus set.
        expect(downloader.calledUrls.map((u) => '$u'), [
          '${_juhany.opusBaseUrl}002.opus',
          '${_juhany.opusBaseUrl}003.opus',
        ]);
        expect(tempDir.listSync().map((f) => f.uri.pathSegments.last).toSet(), {
          '002.opus',
          '003.opus',
        });
      },
    );

    test('a surah file reports its progress while it arrives', () async {
      final downloader = _ProgressDownloader();
      final fractions = <double>[];
      final strategy = GappedDownloadStrategy(
        startSurah: 2,
        startAyah: 1,
        endSurah: 3,
        endAyah: 2,
        reciter: _juhany,
        destinationDirectory: tempDir,
        downloader: downloader,
        quranMetadata: metadata,
        onFraction: fractions.add,
      );

      expect(await strategy.downloadFiles(), isTrue);
      // Two files, each arriving in halves: never stuck at 0 until a whole
      // file is in, and ending at 1.
      expect(fractions, [0.25, 0.5, 0.5, 0.75, 1.0, 1.0]);
    });

    test('part of a surah is cut out of its file, an ayah at a time', () async {
      final server = _RangeServer();
      final strategy = GappedDownloadStrategy(
        startSurah: 2,
        startAyah: 2,
        endSurah: 3,
        endAyah: 1,
        reciter: _juhanyMp3,
        destinationDirectory: tempDir,
        downloader: server,
        quranMetadata: metadata,
        timings: _timings,
      );

      expect(await strategy.downloadFiles(), isTrue);
      // Each surah file's head read once, then each ayah's own bytes: 527
      // plus 16 a millisecond. 3:1 opens the surah, so it starts at 0.
      expect(server.ranges, [
        '002.mp3 0-65535',
        '002.mp3 ${527 + 9000 * 16}-${527 + 14000 * 16 - 1}',
        '002.mp3 ${527 + 14000 * 16}-${527 + 20000 * 16 - 1}',
        '003.mp3 0-65535',
        '003.mp3 527-${527 + 8000 * 16 - 1}',
      ]);
      expect(server.calledUrls, isEmpty);
      expect(tempDir.listSync().map((f) => f.uri.pathSegments.last).toSet(), {
        '002002.mp3',
        '002003.mp3',
        '003001.mp3',
      });
      expect(File('${tempDir.path}/002002.mp3').lengthSync(), 5000 * 16);
    });

    test('an ayah already in its surah file is not fetched again', () async {
      writeSurahFile(2);
      final server = _RangeServer();
      final strategy = GappedDownloadStrategy(
        startSurah: 2,
        startAyah: 2,
        endSurah: 2,
        endAyah: 3,
        reciter: _juhany,
        destinationDirectory: tempDir,
        downloader: server,
        quranMetadata: metadata,
        timings: _timings,
      );

      expect(await strategy.downloadFiles(), isTrue);
      expect(server.ranges, isEmpty);
    });

    test('ayah files make a surah partial, then complete', () {
      File('${tempDir.path}/002001.mp3').writeAsBytesSync([1]);
      File('${tempDir.path}/002002.mp3').writeAsBytesSync([1]);
      expect(
        computeSurahStatuses(tempDir, metadata.getSurahs(), gapless: true)[2],
        SurahDownloadStatus.partial,
      );
      File('${tempDir.path}/002003.mp3').writeAsBytesSync([1]);
      expect(
        computeSurahStatuses(tempDir, metadata.getSurahs(), gapless: true)[2],
        SurahDownloadStatus.complete,
      );
    });

    test('a surah is complete once its one file is on disk', () {
      writeSurahFile(2);
      expect(
        computeSurahStatuses(tempDir, metadata.getSurahs(), gapless: true),
        {
          1: SurahDownloadStatus.none,
          2: SurahDownloadStatus.complete,
          3: SurahDownloadStatus.none,
        },
      );
    });
  });

  group('queue', () {
    test('an ayah is its timed span of the surah file', () {
      writeSurahFile(2);
      final clip = makeQueue(start: const AyahPosition(2, 2)).clipFor(2, 2);
      expect(clip?.path, endsWith('002.mp3'));
      expect(clip?.start, const Duration(seconds: 9));
      expect(clip?.end, const Duration(seconds: 14));
    });

    test('entering a surah starts at the file start, for its Bismillah', () {
      writeSurahFile(2);
      final queue = makeQueue(start: const AyahPosition(2, 1));
      expect(queue.clipFor(2, 1, withLeadIn: true)?.start, Duration.zero);
      expect(queue.clipFor(2, 1)?.start, const Duration(seconds: 5));
    });

    test('an ayah cut out on its own is played whole', () {
      File('${tempDir.path}/002002.mp3').writeAsBytesSync([1]);
      final clip = makeQueue(start: const AyahPosition(2, 2)).clipFor(2, 2);
      expect(clip?.path, endsWith('002002.mp3'));
      expect(clip?.start, isNull);
      expect(clip?.end, isNull);
    });

    test('nothing to play without the file or without a timing', () {
      final queue = makeQueue(start: const AyahPosition(2, 1));
      expect(queue.clipFor(2, 1), isNull);
      writeSurahFile(3);
      expect(queue.clipFor(3, 2), isNull);
    });
  });

  group('playback', () {
    test('plays the surah file straight through, ayah after ayah', () async {
      writeSurahFile(2);
      writeSurahFile(3);
      final engine = FakeAudioPlayerEngine();
      final service = AudioPlaybackService(
        queue: makeQueue(start: const AyahPosition(2, 1)),
        engine: engine,
      );

      await service.play();
      expect(service.state, PlaybackState.playing);
      expect(engine.loadedPaths.single, endsWith('002.mp3'));
      // One clip for the whole surah, Bismillah included: from the file
      // start to the last ayah's end, so the player never stops between.
      expect(engine.clipCalls.single, (
        Duration.zero,
        const Duration(seconds: 20),
      ));
      expect(service.currentAyah, 1);
      expect(service.duration, const Duration(seconds: 9));

      // Ayah 1 ends at 9 s: the queue and highlight move on by themselves,
      // with nothing reloaded or re-clipped.
      engine.firePosition(const Duration(seconds: 10));
      await pump();
      expect(service.currentAyah, 2);
      expect(service.position, const Duration(seconds: 1));
      expect(service.duration, const Duration(seconds: 5));
      engine.firePosition(const Duration(seconds: 15));
      await pump();
      expect(service.currentAyah, 3);
      expect(engine.loadedPaths, hasLength(1));
      expect(engine.clipCalls, hasLength(1));

      // The run's end is the surah's: on into the next surah's file.
      engine.fireCompleted();
      await pump();
      expect(service.currentSurah, 3);
      expect(service.currentAyah, 1);
      expect(engine.loadedPaths.last, endsWith('003.mp3'));

      await service.close();
    });

    test(
      'a completion before the last ticks still lands after the run',
      () async {
        writeSurahFile(2);
        writeSurahFile(3);
        final engine = FakeAudioPlayerEngine();
        final service = AudioPlaybackService(
          queue: makeQueue(start: const AyahPosition(2, 2)),
          engine: engine,
        );

        await service.play();
        expect(engine.clipCalls.single, (
          const Duration(seconds: 9),
          const Duration(seconds: 20),
        ));
        // No position ever reported past 2:2's end.
        engine.fireCompleted();
        await pump();
        expect(service.currentSurah, 3);
        expect(service.currentAyah, 1);

        await service.close();
      },
    );

    test('a seek is into the ayah being heard', () async {
      writeSurahFile(2);
      final engine = FakeAudioPlayerEngine();
      final service = AudioPlaybackService(
        queue: makeQueue(start: const AyahPosition(2, 1)),
        engine: engine,
      );

      await service.play();
      engine.firePosition(const Duration(seconds: 10));
      await pump();
      expect(service.currentAyah, 2);
      await service.seek(const Duration(seconds: 2));
      // Ayah 2 starts 9 s into the run's clip, which starts at the file start.
      expect(engine.seekCalls.last, const Duration(seconds: 11));

      await service.close();
    });

    test('an ayah repeat plays each ayah as its own clip', () async {
      writeSurahFile(2);
      final engine = FakeAudioPlayerEngine();
      final queue = makeQueue(start: const AyahPosition(2, 2))
        ..setAyahRepeatCount(2);
      final service = AudioPlaybackService(queue: queue, engine: engine);

      await service.play();
      expect(engine.clipCalls.single, (
        const Duration(seconds: 9),
        const Duration(seconds: 14),
      ));
      engine.fireCompleted();
      await pump();
      expect(service.currentAyah, 2);
      expect(engine.clipCalls.last, (
        const Duration(seconds: 9),
        const Duration(seconds: 14),
      ));

      await service.close();
    });

    test('a repeat chosen mid-run replays the ayah being heard', () async {
      writeSurahFile(2);
      final engine = FakeAudioPlayerEngine();
      final queue = makeQueue(start: const AyahPosition(2, 1));
      final service = AudioPlaybackService(queue: queue, engine: engine);

      await service.play();
      queue.setAyahRepeatCount(2);
      engine.firePosition(const Duration(seconds: 10));
      await pump();
      expect(service.currentAyah, 1);
      expect(engine.clipCalls.last.$2, const Duration(seconds: 9));

      await service.close();
    });

    test('a run stops at the end of the selected range', () async {
      writeSurahFile(2);
      final engine = FakeAudioPlayerEngine();
      final queue = makeQueue(start: const AyahPosition(2, 1))
        ..setRange(const AyahPosition(2, 1), const AyahPosition(2, 2));
      final service = AudioPlaybackService(queue: queue, engine: engine);

      await service.play();
      expect(engine.clipCalls.single.$2, const Duration(seconds: 14));
      engine.firePosition(const Duration(seconds: 10));
      await pump();
      expect(service.currentAyah, 2);
      engine.fireCompleted();
      await pump();
      expect(service.state, PlaybackState.stopped);

      await service.close();
    });

    test('an untimed ayah reads as missing audio', () async {
      writeSurahFile(3);
      final engine = FakeAudioPlayerEngine();
      final service = AudioPlaybackService(
        queue: makeQueue(start: const AyahPosition(3, 2)),
        engine: engine,
      );

      await service.play();
      expect(service.isCurrentAudioMissing, isTrue);
      expect(service.state, PlaybackState.stopped);

      await service.close();
    });

    test('probing a gapless ayah reads its timing, not the file', () async {
      writeSurahFile(2);
      final engine = FakeAudioPlayerEngine();
      final service = AudioPlaybackService(
        queue: makeQueue(start: const AyahPosition(2, 1)),
        engine: engine,
      );

      expect(await service.probeDuration(2, 3), const Duration(seconds: 6));
      expect(engine.probedPaths, isEmpty);

      await service.close();
    });
  });
}
