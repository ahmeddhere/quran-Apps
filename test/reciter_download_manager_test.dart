import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:quran_app/features/audio/data/audio_manager_controller.dart';
import 'package:quran_app/features/audio/data/reciter_download_manager.dart';
import 'package:quran_app/features/audio/domain/audio_downloader.dart';
import 'package:quran_app/features/audio/domain/reciter.dart';
import 'package:quran_app/features/quran/domain/surah.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/fake_audio_download_repository.dart';
import 'support/fake_audio_downloader.dart';
import 'support/fake_free_space_provider.dart';
import 'support/fake_quran_metadata_repository.dart';
import 'support/fake_reciter_repository.dart';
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
  baseUrl: 'https://everyayah.com/data/Test_Reciter/',
  isGapless: false,
);

void main() {
  late Directory audioRoot;
  late SharedPreferences prefs;

  final metadata = FakeQuranMetadataRepository([
    _surah(1, 7),
    _surah(2, 3),
    _surah(3, 2),
  ]);

  setUp(() async {
    audioRoot = Directory.systemTemp.createTempSync('reciter_downloads_test');
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
  });

  tearDown(() {
    if (audioRoot.existsSync()) audioRoot.deleteSync(recursive: true);
  });

  ReciterDownloadManager manager(AudioDownloader downloader) =>
      ReciterDownloadManager(
        audio: AudioManagerController(
          reciters: const FakeReciterRepository([_reciter]),
          downloads: FakeAudioDownloadRepository(),
          downloader: downloader,
          freeSpaceProvider: FakeFreeSpaceProvider(1 << 40),
          quranMetadata: metadata,
          audioRoot: audioRoot,
        ),
        prefs: prefs,
      );

  Future<void> idle(ReciterDownloadManager m) async {
    while (m.isBusy) {
      await Future<void>.delayed(const Duration(milliseconds: 5));
    }
  }

  bool onDisk(String name) => audioRoot
      .listSync(recursive: true)
      .any((e) => e is File && e.path.endsWith(name));

  Surah surah(int n) => metadata.getSurahs().firstWhere((s) => s.number == n);

  test(
    'a second tap on a Surah already downloading starts no second run',
    () async {
      final inner = FakeAudioDownloader();
      final gated = GatedAudioDownloader(inner);
      final m = manager(gated);

      m.downloadSurah(_reciter, surah(2));
      m.downloadSurah(_reciter, surah(2));
      await Future<void>.delayed(Duration.zero);
      expect(m.isDownloading(_reciter.id, surah: 2), isTrue);
      expect(m.isQueued(_reciter.id, surah: 2), isFalse);

      gated.release();
      await idle(m);
      // Three ayahs plus the shared Bismillah, each fetched once.
      expect(inner.calledUrls, hasLength(4));
      expect(m.failureOf(_reciter.id, surah: 2), isNull);
      expect(onDisk('002003.mp3'), isTrue);
    },
  );

  test('"all" absorbs the reciter\'s waiting Surahs, and a Surah it covers '
      'is not queued again', () async {
    final gated = GatedAudioDownloader(FakeAudioDownloader());
    final m = manager(gated);

    m.downloadSurah(_reciter, surah(1)); // runs
    m.downloadSurah(_reciter, surah(2)); // waits
    m.downloadAll(_reciter);
    expect(m.isQueued(_reciter.id, surah: 2), isFalse);
    expect(m.isQueued(_reciter.id), isTrue);

    m.downloadSurah(_reciter, surah(3));
    expect(m.isQueued(_reciter.id, surah: 3), isFalse);

    gated.release();
    await idle(m);
    expect(m.hasAllJob(_reciter.id), isFalse);
    expect(onDisk('003002.mp3'), isTrue);
  });

  test('cancelling a waiting job drops it', () async {
    final gated = GatedAudioDownloader(FakeAudioDownloader());
    final m = manager(gated);

    m.downloadSurah(_reciter, surah(1));
    m.downloadSurah(_reciter, surah(2));
    m.cancel(_reciter.id, surah: 2);
    expect(m.isQueued(_reciter.id, surah: 2), isFalse);

    gated.release();
    await idle(m);
    expect(onDisk('002001.mp3'), isFalse);
    expect(prefs.getStringList(ReciterDownloadManager.pendingKey), isNull);
  });

  test('the queue is saved, and a new launch resumes it', () async {
    final gated = GatedAudioDownloader(FakeAudioDownloader());
    final first = manager(gated);
    first.downloadSurah(_reciter, surah(2));
    first.downloadAll(_reciter);
    await Future<void>.delayed(Duration.zero);
    expect(prefs.getStringList(ReciterDownloadManager.pendingKey), [
      '7:2',
      '7:all',
    ]);

    // The app killed mid-run: a fresh manager over the same preferences.
    final second = manager(FakeAudioDownloader());
    second.resumePending();
    await idle(second);
    expect(onDisk('003002.mp3'), isTrue);
    expect(prefs.getStringList(ReciterDownloadManager.pendingKey), isNull);
  });

  test(
    'a job that keeps failing is reported, and queuing it again clears that',
    () async {
      final failing = '${_reciter.baseUrl}003001.mp3';
      final downloader = FakeAudioDownloader(failingUrls: {failing});
      final m = manager(downloader);

      m.downloadSurah(_reciter, surah(3));
      await idle(m);
      expect(m.failureOf(_reciter.id, surah: 3), isNotNull);

      downloader.failingUrls = {};
      m.downloadSurah(_reciter, surah(3));
      expect(m.failureOf(_reciter.id, surah: 3), isNull);
      await idle(m);
      expect(m.failureOf(_reciter.id, surah: 3), isNull);
      expect(onDisk('003001.mp3'), isTrue);
    },
    // The strategy's real retry backoff runs here: 2 + 4 + 6 s.
    timeout: const Timeout(Duration(seconds: 60)),
  );
}
