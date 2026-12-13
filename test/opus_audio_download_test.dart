import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';

import 'package:flutter_test/flutter_test.dart';
import 'package:quran_app/features/audio/data/gapless_reciters.dart';
import 'package:quran_app/features/audio/data/gapped_download_strategy.dart';
import 'package:quran_app/features/audio/data/quran_app_timing_database.dart';
import 'package:quran_app/features/audio/data/recitation_timings.dart';
import 'package:quran_app/features/audio/data/reciter_audio_directory.dart';
import 'package:quran_app/features/audio/domain/audio_downloader.dart';
import 'package:quran_app/features/audio/domain/audio_format.dart';
import 'package:quran_app/features/audio/domain/reciter.dart';
import 'package:quran_app/features/audio/domain/surah_download_status.dart';
import 'package:quran_app/features/quran/domain/surah.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'support/fake_audio_downloader.dart';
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

const _zahrani = Reciter(
  id: 102,
  name: 'Abdulaziz Az-Zahrani',
  baseUrl:
      'https://download.quranicaudio.com/quran/abdulaziz_bin_saleh_alzahrani/',
  opusBaseUrl:
      'https://download.quranicaudio.com/quran/abdulaziz_bin_saleh_alzahrani/opus/',
  isGapless: true,
  databaseName: 'abdulaziz_zahrani',
);

const _mp3Only = Reciter(
  id: 103,
  name: 'MP3 only',
  baseUrl: 'https://example.com/mp3/',
  isGapless: true,
);

void main() {
  group('surahAudioFormatFor', () {
    test('uses Opus when the reciter has an Opus URL', () {
      final format = surahAudioFormatFor(_zahrani, isIOS: false);
      expect(format.extension, 'opus');
      expect(format.baseUrl, _zahrani.opusBaseUrl);
    });

    test('uses MP3 without an Opus URL', () {
      final format = surahAudioFormatFor(_mp3Only, isIOS: false);
      expect(format.extension, 'mp3');
      expect(format.baseUrl, _mp3Only.baseUrl);
    });

    test('always uses MP3 on iOS', () {
      final format = surahAudioFormatFor(_zahrani, isIOS: true);
      expect(format.extension, 'mp3');
      expect(format.baseUrl, _zahrani.baseUrl);
    });
  });

  test('the catalog gives Az-Zahrani Opus and his timing database', () {
    final zahrani = GaplessReciters.all.firstWhere((r) => r.id == 102);
    expect(zahrani.opusBaseUrl, _zahrani.opusBaseUrl);
    expect(zahrani.databaseName, 'abdulaziz_zahrani');
    // Folders stay the id, so files already on a device are still found.
    expect(zahrani.folderName, '102');
  });

  group('gapless download', () {
    late Directory root;
    final metadata = FakeQuranMetadataRepository([
      _surah(1, 7),
      _surah(2, 5),
      _surah(3, 3),
    ]);

    setUp(() => root = Directory.systemTemp.createTempSync('opus_download'));
    tearDown(() => root.deleteSync(recursive: true));

    GappedDownloadStrategy strategy(
      FakeAudioDownloader downloader, {
      Reciter reciter = _zahrani,
    }) => GappedDownloadStrategy(
      startSurah: 1,
      startAyah: 1,
      endSurah: 3,
      endAyah: 3,
      reciter: reciter,
      destinationDirectory: reciterAudioDirectory(root, reciter),
      downloader: downloader,
      quranMetadata: metadata,
      retryDelay: Duration.zero,
    );

    test(
      'fetches one Opus file per surah, from the start to end surah',
      () async {
        final downloader = FakeAudioDownloader();
        expect(await strategy(downloader).downloadFiles(), isTrue);
        expect(downloader.calledUrls.map((u) => u.toString()), [
          '${_zahrani.opusBaseUrl}001.opus',
          '${_zahrani.opusBaseUrl}002.opus',
          '${_zahrani.opusBaseUrl}003.opus',
        ]);
        final dir = reciterAudioDirectory(root, _zahrani);
        expect(File('${dir.path}/003.opus').existsSync(), isTrue);
      },
    );

    test('skips surahs already on disk, an old MP3 included', () async {
      final dir = reciterAudioDirectory(root, _zahrani)
        ..createSync(recursive: true);
      File('${dir.path}/001.mp3').writeAsStringSync('old');
      File('${dir.path}/002.opus').writeAsStringSync('new');
      final downloader = FakeAudioDownloader();
      expect(await strategy(downloader).downloadFiles(), isTrue);
      expect(downloader.calledUrls.map((u) => u.toString()), [
        '${_zahrani.opusBaseUrl}003.opus',
      ]);
      expect(strategy(FakeAudioDownloader()).estimatedBytesRequired(), 0);
    });

    test('fetches MP3 for a reciter without Opus', () async {
      final downloader = FakeAudioDownloader();
      await strategy(downloader, reciter: _mp3Only).downloadFiles();
      expect(
        downloader.calledUrls.first.toString(),
        '${_mp3Only.baseUrl}001.mp3',
      );
    });

    test('a surah in Opus counts as downloaded', () {
      final dir = Directory('${root.path}/x')..createSync();
      File('${dir.path}/002.opus').writeAsStringSync('a');
      final statuses = computeSurahStatuses(dir, [
        _surah(1, 7),
        _surah(2, 5),
      ], gapless: true);
      expect(statuses[1], SurahDownloadStatus.none);
      expect(statuses[2], SurahDownloadStatus.complete);
    });
  });

  group('RecitationTimings from a quran.app database', () {
    test('an ayah ends where the next starts, the last at ayah 999', () {
      final timings = RecitationTimings.fixed(
        const {},
        starts: {
          102: [
            (surah: 3, ayah: 1, timeMs: 0),
            (surah: 3, ayah: 2, timeMs: 18890),
            (surah: 3, ayah: 3, timeMs: 27864),
            (surah: 3, ayah: 999, timeMs: 40000),
          ],
        },
      );
      expect(timings.hasTimings(102), isTrue);
      expect(timings.spanOf(102, 3, 2), (
        start: const Duration(milliseconds: 18890),
        end: const Duration(milliseconds: 27864),
      ));
      expect(
        timings.spanOf(102, 3, 3)?.end,
        const Duration(milliseconds: 40000),
      );
    });

    test('without an end marker the synced span ends the last ayah', () {
      final timings = RecitationTimings.fixed(
        {
          102: [
            (surah: 1, ayah: 1, startMs: 100, endMs: 5000),
            (surah: 1, ayah: 2, startMs: 5000, endMs: 9000),
          ],
        },
        starts: {
          102: [
            (surah: 1, ayah: 1, timeMs: 0),
            (surah: 1, ayah: 2, timeMs: 4800),
          ],
        },
      );
      // The database wins where it can say.
      expect(timings.spanOf(102, 1, 1), (
        start: Duration.zero,
        end: const Duration(milliseconds: 4800),
      ));
      expect(timings.spanOf(102, 1, 2), (
        start: const Duration(milliseconds: 4800),
        end: const Duration(milliseconds: 9000),
      ));
    });
  });

  test('a quran.app database zip is unzipped to <db>.db and read', () async {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    final work = Directory.systemTemp.createTempSync('timing_db');
    addTearDown(() => work.deleteSync(recursive: true));

    // A database shaped like quran.app's, zipped as the server serves it.
    final source = '${work.path}/src.db';
    final db = await openDatabase(source);
    await db.execute(
      'CREATE TABLE timings(sura int, ayah int, time int, '
      'primary key(sura,ayah))',
    );
    for (final (ayah, time) in [(1, 0), (2, 18890), (999, 40000)]) {
      await db.insert('timings', {'sura': 3, 'ayah': ayah, 'time': time});
    }
    await db.close();
    final bytes = File(source).readAsBytesSync();
    final archive = Archive()
      ..addFile(ArchiveFile('abdulaziz_zahrani.db', bytes.length, bytes));
    final zip = Uint8List.fromList(ZipEncoder().encode(archive));

    final root = Directory('${work.path}/audio');
    final downloader = _OneFile(
      QuranAppTimingDatabase.urlFor('abdulaziz_zahrani'),
      zip,
    );
    expect(QuranAppTimingDatabase.isDownloaded(root, _zahrani), isFalse);
    await QuranAppTimingDatabase.download(root, _zahrani, downloader);
    expect(
      QuranAppTimingDatabase.fileFor(root, _zahrani)!.path,
      endsWith('102${Platform.pathSeparator}abdulaziz_zahrani.db'),
    );
    expect(QuranAppTimingDatabase.isDownloaded(root, _zahrani), isTrue);

    // Downloaded once: a second call fetches nothing.
    await QuranAppTimingDatabase.download(root, _zahrani, downloader);
    expect(downloader.calls, 1);

    final rows = await QuranAppTimingDatabase.readAll(root, [_zahrani]);
    final timings = RecitationTimings.fixed(const {}, starts: rows);
    expect(timings.spanOf(102, 3, 2), (
      start: const Duration(milliseconds: 18890),
      end: const Duration(milliseconds: 40000),
    ));
  });
}

class _OneFile implements AudioDownloader {
  final Uri url;
  final Uint8List bytes;
  int calls = 0;

  _OneFile(this.url, this.bytes);

  @override
  Future<Uint8List> download(Uri url) async {
    calls++;
    if (url != this.url) throw StateError('unexpected $url');
    return bytes;
  }
}
