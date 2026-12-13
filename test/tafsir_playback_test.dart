import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:audio_service/audio_service.dart' as media;
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:quran_app/core/audio/audio_format_policy.dart';
import 'package:quran_app/core/database/app_database.dart';
import 'package:quran_app/features/audio/data/audio_playback_service.dart';
import 'package:quran_app/features/audio/data/audio_queue.dart';
import 'package:quran_app/features/audio/data/per_ayah_tafsir_reciters.dart';
import 'package:quran_app/features/audio/data/playback_state_repository.dart';
import 'package:quran_app/features/audio/data/quran_audio_handler.dart';
import 'package:quran_app/features/audio/data/tafsir_audio_config.dart';
import 'package:quran_app/features/audio/data/tafsir_audio_store.dart';
import 'package:quran_app/features/audio/data/tafsir_playback_controller.dart';
import 'package:quran_app/features/audio/data/tafsir_timing_database_data_source.dart';
import 'package:quran_app/features/audio/data/tafsir_timing_table.dart';
import 'package:quran_app/features/audio/domain/ayah_position.dart';
import 'package:quran_app/features/audio/domain/playback_state.dart';
import 'package:quran_app/features/audio/domain/reciter.dart';
import 'package:quran_app/features/audio/domain/tafsir_reciter.dart';
import 'package:quran_app/features/audio/domain/tafsir_timing.dart';
import 'package:quran_app/features/quran/domain/surah.dart';
import 'package:quran_app/features/settings/data/app_settings.dart';
import 'package:quran_app/features/settings/domain/download_amount.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'support/build_test_audio_download_controller.dart';
import 'support/fake_audio_player_engine.dart';
import 'support/fake_quran_metadata_repository.dart';

/// A stand-in for the network: records what was requested, hands back bytes,
/// or fails on demand.
class _FakeDownloader extends http.BaseClient {
  final List<Uri> requested = [];

  /// Number of leading calls that fail, so a retry after a failure can be
  /// tested without reaching a real server.
  int failuresRemaining = 0;

  /// What each of those failures throws — the phone being offline, unless a
  /// test says otherwise.
  Object failure = const SocketException('Network is unreachable');

  /// When set, the server answers with this status instead of the file.
  int? statusCode;

  /// When set, any URL still carrying a space (`%20`) answers 404 — what a
  /// phone behind a proxy that mangles `%20` sees — while the space-free alias
  /// is served.
  bool spacesNotFound = false;
  Uint8List bytes = Uint8List.fromList([1, 2, 3, 4]);

  /// When set, the next response promises more bytes than it delivers — a
  /// connection that dropped midway but closed the stream cleanly.
  bool truncateNext = false;

  /// When set, every download waits on it — a stand-in for a slow network, so
  /// a Stop can land while a fetch is still outstanding.
  Completer<void>? gate;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    requested.add(request.url);
    final gate = this.gate;
    if (gate != null) await gate.future;
    if (failuresRemaining > 0) {
      failuresRemaining--;
      throw failure;
    }
    if (spacesNotFound && request.url.path.contains('%20')) {
      return http.StreamedResponse(const Stream.empty(), 404);
    }
    final status = statusCode;
    if (status != null) {
      return http.StreamedResponse(const Stream.empty(), status);
    }
    if (truncateNext) {
      truncateNext = false;
      return http.StreamedResponse(
        Stream.value(bytes.sublist(0, 2)),
        200,
        contentLength: bytes.length,
      );
    }
    // Two chunks, so a download has a halfway point to report progress at.
    final half = bytes.length ~/ 2;
    return http.StreamedResponse(
      Stream.fromIterable([bytes.sublist(0, half), bytes.sublist(half)]),
      200,
      contentLength: bytes.length,
    );
  }
}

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

/// Lets the awaits inside the service's own handlers run before assertions.
Future<void> pump() => Future<void>.delayed(Duration.zero);

/// Lets a whole continuation run: reaching the segment's end fires a callback
/// that queries the timing table, may download a file, and only then starts the
/// next segment — several awaits deep, so one turn of the microtask queue is
/// not enough to see the result.
/// Real delays rather than bare microtask turns: a continuation that crosses
/// into another file downloads it, and writing and renaming a file is I/O that
/// no number of microtask turns will complete.
Future<void> settle() async {
  for (var i = 0; i < 50; i++) {
    await Future<void>.delayed(const Duration(milliseconds: 2));
  }
}

void main() {
  // These fakes serve any file name; Opus-first ordering is covered by
  // audio_format_policy_test.dart, so here the declared format is asked.
  setUpAll(() => AudioFormatPolicy.debugPlaysOpusOverride = false);
  tearDownAll(() => AudioFormatPolicy.debugPlaysOpusOverride = null);
  setUp(AudioFormatAvailability.instance.clear);

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  late Directory tempDir;
  late Database db;
  late TafsirTimingDatabaseDataSource timings;
  late _FakeDownloader downloader;
  late TafsirAudioStore store;
  late FakeAudioPlayerEngine engine;
  late AudioPlaybackService playback;
  late TafsirPlaybackController tafsir;

  final metadata = FakeQuranMetadataRepository([
    _surah(1, 7),
    _surah(2, 5),
    _surah(114, 6),
  ]);

  /// Two files' worth of timings: 1:1-1:2 in the first, 1:3 and 2:1 in the
  /// second, so one fixture covers staying inside a file, crossing to another,
  /// and crossing a surah boundary.
  Future<void> seedTimings() async {
    await timings.ensureReciter(
      id: TafsirReciterTable.abdiqaniCayniId,
      name: TafsirReciterTable.abdiqaniCayniName,
    );
    Future<void> insert(String file, int surah, int ayah, int start, int end) =>
        db.insert(TafsirTimingTable.name, {
          TafsirTimingTable.columnReciterId: TafsirReciterTable.abdiqaniCayniId,
          TafsirTimingTable.columnFileName: file,
          TafsirTimingTable.columnSurahNumber: surah,
          TafsirTimingTable.columnAyahNumber: ayah,
          TafsirTimingTable.columnStartMs: start,
          TafsirTimingTable.columnEndMs: end,
        });
    await insert('hizb one.mp3', 1, 1, 56100, 76500);
    await insert('hizb one.mp3', 1, 2, 76500, 94300);
    await insert('hizb two.mp3', 1, 3, 1000, 5000);
    await insert('hizb two.mp3', 2, 1, 5000, 9000);
  }

  setUp(() async {
    tempDir = Directory.systemTemp.createTempSync('tafsir_playback_test');
    db = await AppDatabase.open(
      migrations: [
        ...TafsirReciterTable.migrations,
        // The schema only — these tests insert their own timings.
        ...TafsirTimingTable.migrations.where(
          (m) =>
              m.version != TafsirTimingTable.seedVersion &&
              m.version != TafsirTimingTable.correctedTimingsVersion,
        ),
      ],
      path: inMemoryDatabasePath,
    );
    timings = TafsirTimingDatabaseDataSource(db);
    downloader = _FakeDownloader();
    store = TafsirAudioStore(
      directory: Directory('${tempDir.path}/tafsir'),
      client: downloader,
      config: TafsirAudioConfig(
        baseUrl: Uri.parse('https://example.test/Tafsiir/Sh_Abdiqani_Cayni'),
      ),
      // These tests assert the first failure, not the retries behind it.
      maxAttempts: 1,
      retryBackoff: Duration.zero,
    );
    engine = FakeAudioPlayerEngine();
    playback = AudioPlaybackService(
      queue: AudioQueue(
        _reciter,
        const AyahPosition(1, 1),
        const AyahPosition(114, 6),
        quranMetadata: metadata,
        audioDirectory: tempDir,
      ),
      engine: engine,
    );
    tafsir = TafsirPlaybackController(
      playback: playback,
      timings: timings,
      store: store,
    );
    await seedTimings();
  });

  tearDown(() async {
    // Ends any continuation a test left in flight — a segment it finished
    // without waiting for what follows — before the player it would drive is
    // closed underneath it.
    await tafsir.stop();
    await settle();
    await playback.close();
    await db.close();
    if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
  });

  group('timing lookup', () {
    test('is keyed on reciter, surah and ayah', () async {
      final timing = await timings.timingFor(
        reciterId: TafsirReciterTable.abdiqaniCayniId,
        surahNumber: 1,
        ayahNumber: 2,
      );

      expect(timing!.fileName, 'hizb one.mp3');
      expect(timing.startMs, 76500);
      expect(timing.endMs, 94300);
    });

    test(
      'finds nothing for another reciter, and nothing is invented',
      () async {
        await timings.ensureReciter(id: 2, name: 'Someone Else');

        expect(
          await timings.timingFor(reciterId: 2, surahNumber: 1, ayahNumber: 1),
          isNull,
        );
        expect(
          await timings.timingFor(
            reciterId: TafsirReciterTable.abdiqaniCayniId,
            surahNumber: 1,
            ayahNumber: 4,
          ),
          isNull,
        );
      },
    );

    test('lists Tafsiir Shuyuukh only — one for the current data', () async {
      // A reciter row without timings is not offered, and no Qur'an reciter
      // can ever appear: the list comes from tafsir_reciters alone.
      await timings.ensureReciter(id: 2, name: 'No Timings Yet');

      final reciters = await tafsir.reciters();

      expect(reciters.map((r) => r.name), ['Sheekh Abdiqani Cayni']);
    });

    test('the controller identifies Sheekh Abdiqani Cayni', () {
      expect(tafsir.reciterId, TafsirReciterTable.abdiqaniCayniId);
      expect(tafsir.reciterName, 'Sheekh Abdiqani Cayni');
    });
  });

  group('URL construction', () {
    test('is the configured base plus the file name, percent-encoded', () {
      final config = TafsirAudioConfig(
        baseUrl: Uri.parse('https://example.test/Tafsiir/Sh_Abdiqani_Cayni'),
      );

      expect(
        config.urlFor('Tafsiirka Xisbiga 14- aad.mp3').toString(),
        'https://example.test/Tafsiir/Sh_Abdiqani_Cayni/'
        'Tafsiirka%20Xisbiga%2014-%20aad.mp3',
      );
    });

    test('a trailing slash on the base does not double up', () {
      final config = TafsirAudioConfig(
        baseUrl: Uri.parse('https://example.test/Tafsiir/'),
      );

      expect(
        config.urlFor('a.mp3').toString(),
        'https://example.test/Tafsiir/a.mp3',
      );
    });

    test('the shipped default points at the Apache file server', () {
      final url = TafsirAudioConfig.dev.urlFor('a.mp3');

      // HTTPS port 443 — the Apache vhost passes /Tafsiir/ through to the
      // document root; cleartext is no longer permitted for this host.
      expect(url.scheme, 'https');
      expect(url.host, '212.47.78.160');
      expect(url.path, '/Tafsiir/1/a.mp3');
    });

    test('per-ayah sheikhs are requested by id, numbered on from 1', () {
      final paths = [
        for (final sheikh in PerAyahTafsirReciters.all)
          sheikh.audioConfig.urlFor('001001.mp3').path,
      ];
      expect(paths, [
        for (var id = 2; id <= 7; id++) '/Tafsiir/$id/001001.mp3',
      ]);
      // A choice saved under the old ids lands on the same sheikh.
      expect(PerAyahTafsirReciters.currentIdFor(202), 3);
      expect(PerAyahTafsirReciters.currentIdFor(1), 1);
    });

    test('requests the timing file name exactly as the data spells it', () {
      final config = TafsirAudioConfig(
        baseUrl: Uri.parse('http://example.test/Tafsiir/Sh_Abdiqani_Cayni'),
      );

      expect(
        config.urlFor('Tafsiirka Xisbiga 23-aad.mp3').toString(),
        'http://example.test/Tafsiir/Sh_Abdiqani_Cayni/'
        'Tafsiirka%20Xisbiga%2023-aad.mp3',
      );
    });
  });

  group('the file cache', () {
    test('downloads the complete file once and reuses it', () async {
      final first = await store.ensureDownloaded('hizb one.mp3');
      final second = await store.ensureDownloaded('hizb one.mp3');

      expect(first, second);
      expect(downloader.requested, hasLength(1));
      expect(File(first).readAsBytesSync(), downloader.bytes);
      expect(await store.isDownloaded('hizb one.mp3'), isTrue);
    });

    test('a failed download leaves no cache file and can be retried', () async {
      downloader.failuresRemaining = 1;

      await expectLater(
        store.ensureDownloaded('hizb one.mp3'),
        throwsA(isA<Exception>()),
      );
      expect(await store.isDownloaded('hizb one.mp3'), isFalse);
      expect(store.fileFor('hizb one.mp3').existsSync(), isFalse);
      expect(
        File('${store.fileFor('hizb one.mp3').path}.part').existsSync(),
        isFalse,
      );

      // The retry succeeds and produces a usable file.
      final path = await store.ensureDownloaded('hizb one.mp3');
      expect(File(path).readAsBytesSync(), downloader.bytes);
      expect(downloader.requested, hasLength(2));
    });

    test('a body shorter than Content-Length is not cached', () async {
      downloader.truncateNext = true;

      await expectLater(
        store.ensureDownloaded('hizb one.mp3'),
        throwsA(isA<Exception>()),
      );
      expect(store.fileFor('hizb one.mp3').existsSync(), isFalse);
      // The partial is kept so the next attempt can resume it, but is never
      // mistaken for the finished file.
      expect(
        File('${store.fileFor('hizb one.mp3').path}.part').existsSync(),
        isTrue,
      );

      // And the retry fetches the whole file.
      final path = await store.ensureDownloaded('hizb one.mp3');
      expect(File(path).readAsBytesSync(), downloader.bytes);
    });

    test('pruning removes files no timing names, and keeps the rest', () async {
      await store.ensureDownloaded('hizb one.mp3');
      await store.directory.create(recursive: true);
      // A first-set download and an abandoned partial one.
      File(
        '${store.directory.path}/Tafsiirka Xisbiga-05aad.mp3',
      ).writeAsBytesSync([1, 2]);
      File('${store.directory.path}/hizb two.mp3.part').writeAsBytesSync([1]);

      final removed = await store.pruneExcept({'hizb one.mp3', 'hizb two.mp3'});

      expect(removed, 2);
      expect(await store.isDownloaded('hizb one.mp3'), isTrue);
      expect(store.directory.listSync().map((f) => f.uri.pathSegments.last), [
        'hizb one.mp3',
      ]);
    });

    test(
      'a 404 for the real name falls back to the space-free alias',
      () async {
        downloader.spacesNotFound = true;

        final path = await store.ensureDownloaded('hizb one.mp3');

        expect(downloader.requested.map((u) => u.pathSegments.last), [
          'hizb one.mp3',
          'hizb_one.mp3',
        ]);
        // Saved under the real name, so lookups and pruning are unchanged.
        expect(path, store.fileFor('hizb one.mp3').path);
        expect(File(path).readAsBytesSync(), downloader.bytes);
      },
    );

    test(
      'a file served under its real name never asks for the alias',
      () async {
        await store.ensureDownloaded('hizb one.mp3');

        expect(downloader.requested, hasLength(1));
      },
    );

    test('only a 404 moves on to the alias', () async {
      downloader.statusCode = 503;

      await expectLater(
        store.ensureDownloaded('hizb one.mp3'),
        throwsA(
          isA<TafsirDownloadException>().having(
            (e) => e.reason,
            'reason',
            TafsirDownloadFailure.serverUnavailable,
          ),
        ),
      );
      expect(downloader.requested, hasLength(1));
    });

    test(
      'pruning moves a download from before the rename to its new name',
      () async {
        await store.directory.create(recursive: true);
        File(
          '${store.directory.path}/Tafsiirka Xisbiga 5-aad.mp3',
        ).writeAsBytesSync([7, 7, 7]);

        final removed = await store.pruneExcept({
          'Tafsiirka_Xisbiga_5-aad.mp3',
        });

        expect(removed, 0, reason: 'renamed, not deleted');
        expect(await store.isDownloaded('Tafsiirka_Xisbiga_5-aad.mp3'), isTrue);
        expect(store.fileFor('Tafsiirka_Xisbiga_5-aad.mp3').readAsBytesSync(), [
          7,
          7,
          7,
        ]);
      },
    );

    test('a truncated file is treated as missing, not played', () async {
      await store.directory.create(recursive: true);
      store.fileFor('hizb one.mp3').writeAsBytesSync([]);

      expect(await store.isDownloaded('hizb one.mp3'), isFalse);
      await store.ensureDownloaded('hizb one.mp3');
      expect(downloader.requested, hasLength(1));
    });

    test('two callers asking at once share one download', () async {
      await Future.wait([
        store.ensureDownloaded('hizb one.mp3'),
        store.ensureDownloaded('hizb one.mp3'),
      ]);

      expect(downloader.requested, hasLength(1));
    });
  });

  group('segment playback', () {
    test('clips the file to the ayah and publishes it', () async {
      await tafsir.playAyah(1, 1);

      expect(engine.loadedPaths, [store.fileFor('hizb one.mp3').path]);
      expect(engine.clipCalls, [
        (
          const Duration(milliseconds: 56100),
          const Duration(milliseconds: 76500),
        ),
      ]);
      // The span is the player's own clip, never a seek left to run past it.
      expect(engine.seekCalls, isEmpty);
      expect(engine.playCalls, 1);
      expect(playback.state, PlaybackState.playing);
      expect(playback.currentSurah, 1);
      expect(playback.currentAyah, 1);
      expect(playback.isPlayingSegment, isTrue);
    });

    test('ends when the clip completes, not on a position tick', () async {
      await tafsir.playAyah(1, 1);
      final pausesBefore = engine.pauseCalls;

      // Position ticks — even one past the timing's end_ms, which the old
      // polling would have acted on — do not end the ayah on their own.
      engine.firePosition(const Duration(milliseconds: 20400));
      engine.firePosition(const Duration(milliseconds: 99999));
      await pump();
      expect(engine.pauseCalls, pausesBefore);
      expect(playback.state, PlaybackState.playing);

      // The engine reporting the clip finished is what winds it down.
      engine.fireCompleted();
      await pump();
      expect(engine.pauseCalls, greaterThan(pausesBefore));
    });

    test('progress and duration cover only the segment', () async {
      await tafsir.playAyah(1, 1);

      // The clip's own length, and positions already relative to it.
      expect(playback.duration, const Duration(milliseconds: 20400));
      engine.firePosition(const Duration(milliseconds: 4000));
      await pump();
      expect(playback.position, const Duration(milliseconds: 4000));
    });

    test('a seek is relative to the segment and clamped to it', () async {
      await tafsir.playAyah(1, 1);
      engine.seekCalls.clear();

      await playback.seek(const Duration(seconds: 5));
      expect(engine.seekCalls.single, const Duration(seconds: 5));

      // Past the segment's end lands on its end, never in the next ayah.
      await playback.seek(const Duration(minutes: 5));
      expect(engine.seekCalls.last, const Duration(milliseconds: 20400));

      // And before its start lands on the start.
      await playback.seek(const Duration(seconds: -5));
      expect(engine.seekCalls.last, Duration.zero);
    });

    test('names the tafsir reciter for the player to show', () async {
      await tafsir.playAyah(1, 1);

      expect(playback.tafsirReciterName, 'Sheekh Abdiqani Cayni');

      await tafsir.stop();
      expect(playback.tafsirReciterName, isNull);
    });
  });

  group('continuation', () {
    test('the next ayah in the same file reuses it, with no reload', () async {
      await tafsir.playAyah(1, 1);
      expect(engine.loadedPaths, hasLength(1));

      engine.fireCompleted();
      await settle();

      expect(
        engine.loadedPaths,
        hasLength(1),
        reason: 'same file, so it is re-clipped rather than reloaded',
      );
      expect(engine.clipCalls.last, (
        const Duration(milliseconds: 76500),
        const Duration(milliseconds: 94300),
      ));
      expect(playback.currentAyah, 2);
      expect(playback.state, PlaybackState.playing);
      expect(downloader.requested, hasLength(1));
    });

    test('a different file is downloaded and loaded', () async {
      await tafsir.playAyah(1, 2);

      engine.fireCompleted();
      await settle();

      expect(engine.loadedPaths, [
        store.fileFor('hizb one.mp3').path,
        store.fileFor('hizb two.mp3').path,
      ]);
      expect(downloader.requested.last.path, endsWith('/hizb%20two.mp3'));
      expect(playback.currentSurah, 1);
      expect(playback.currentAyah, 3);
    });

    test('the end of a surah continues into the next surah', () async {
      await tafsir.playAyah(1, 3);

      // 1:3 is the last ayah of surah 1 that has a timing; 2:1 is next.
      engine.fireCompleted();
      await settle();

      expect(playback.currentSurah, 2);
      expect(playback.currentAyah, 1);
      expect(tafsir.currentTiming!.startMs, 5000);
      expect(tafsir.isActive, isTrue);
    });

    test('running out of timings stops instead of guessing', () async {
      await tafsir.playAyah(2, 1);

      engine.fireCompleted();
      await settle();

      expect(tafsir.isActive, isFalse);
      expect(tafsir.currentTiming, isNull);
      expect(playback.state, PlaybackState.stopped);
    });
  });

  group('selected range', () {
    test('stops after the range last ayah', () async {
      playback.queue.setRange(
        const AyahPosition(1, 1),
        const AyahPosition(1, 2),
      );
      await tafsir.playAyah(1, 1);
      engine.fireCompleted();
      await settle();
      expect(playback.currentAyah, 2);
      expect(tafsir.isActive, isTrue);

      engine.fireCompleted();
      await settle();
      expect(tafsir.isActive, isFalse);
      expect(playback.state, PlaybackState.stopped);
    });

    test('single ayah plays once and stops', () async {
      playback.queue.setRange(
        const AyahPosition(1, 2),
        const AyahPosition(1, 2),
      );
      await tafsir.playAyah(1, 2);
      engine.fireCompleted();
      await settle();
      expect(tafsir.isActive, isFalse);
    });
  });

  group('stopping', () {
    test('stops playback and cancels the continuation', () async {
      await tafsir.playAyah(1, 1);

      await tafsir.stop();
      expect(playback.state, PlaybackState.stopped);
      expect(tafsir.isActive, isFalse);
      expect(playback.isPlayingSegment, isFalse);

      // A position tick already in flight must not restart anything.
      engine.fireCompleted();
      await settle();
      expect(playback.state, PlaybackState.stopped);
      expect(playback.currentAyah, 1, reason: 'nothing advanced');
    });

    test('the player own Stop also cancels continuation', () async {
      await tafsir.playAyah(1, 1);

      // What the mini player's Stop button reaches — not the controller.
      await playback.stop();

      engine.fireCompleted();
      await settle();
      expect(playback.state, PlaybackState.stopped);
      expect(engine.loadedPaths, hasLength(1));
    });

    test(
      'a download still in flight when stopped never starts playing',
      () async {
        final gate = Completer<void>();
        downloader.gate = gate;

        // Tafsiir tapped, then Stop pressed while the fetch is outstanding.
        final pending = tafsir.playAyah(1, 1);
        await pump();
        await tafsir.stop();

        gate.complete();
        await pending;
        await pump();

        expect(engine.loadedPaths, isEmpty, reason: 'nothing was ever loaded');
        expect(engine.playCalls, 0);
        expect(playback.state, PlaybackState.stopped);
        expect(tafsir.isActive, isFalse);
      },
    );
  });

  group('missing timing or audio', () {
    test('an ayah with no timing reports it and plays nothing', () async {
      await expectLater(
        tafsir.playAyah(1, 4),
        throwsA(
          isA<TafsirUnavailableException>().having(
            (e) => e.message,
            'message',
            'Tafsiir for 1:4 is not available yet.',
          ),
        ),
      );
      expect(engine.loadedPaths, isEmpty);
      expect(tafsir.isActive, isFalse);
      expect(playback.state, PlaybackState.stopped);
    });

    test('a failed download reports it and is retryable', () async {
      downloader.failuresRemaining = 1;

      await expectLater(
        tafsir.playAyah(1, 1),
        throwsA(
          isA<TafsirUnavailableException>().having(
            (e) => e.message,
            'message',
            contains('No internet connection'),
          ),
        ),
      );
      expect(engine.loadedPaths, isEmpty);
      expect(tafsir.isActive, isFalse);

      // Tapping Tafsiir again works.
      await tafsir.playAyah(1, 1);
      expect(playback.state, PlaybackState.playing);
      expect(playback.currentAyah, 1);
    });
  });

  group('a failed download says why', () {
    Future<String> messageFor(void Function() setUp) async {
      setUp();
      try {
        await tafsir.playAyah(1, 1);
      } on TafsirUnavailableException catch (error) {
        return error.message;
      }
      fail('the download was expected to fail');
    }

    test('the phone is offline', () async {
      expect(
        await messageFor(() => downloader.failuresRemaining = 1),
        'No internet connection. Connect and tap Tafsiir again.',
      );
    });

    test('the server refuses the connection', () async {
      expect(
        await messageFor(() {
          downloader
            ..failuresRemaining = 1
            ..failure = http.ClientException('Connection refused');
        }),
        'The Tafsiir server is not responding. Try again later.',
      );
    });

    test('the server errors', () async {
      expect(
        await messageFor(() => downloader.statusCode = 503),
        'The Tafsiir server is not responding. Try again later.',
      );
    });

    test('the file is not on the server', () async {
      expect(
        await messageFor(() => downloader.statusCode = 404),
        'This Tafsiir audio is not on the server yet.',
      );
    });

    test('the connection drops midway', () async {
      expect(
        await messageFor(() => downloader.truncateNext = true),
        'The download was interrupted. Tap Tafsiir to try again.',
      );
    });

    test('the connection stalls', () async {
      expect(
        await messageFor(() {
          downloader
            ..failuresRemaining = 1
            ..failure = TimeoutException('no bytes');
        }),
        'The internet connection is too slow. Try again on a better one.',
      );
    });

    test('the player is left stopped, not preparing', () async {
      await messageFor(() => downloader.failuresRemaining = 1);

      expect(playback.state, PlaybackState.stopped);
      expect(tafsir.isActive, isFalse);
      expect(tafsir.downloadProgress, isNull);
    });
  });

  group('the player while tafsir is active', () {
    test(
      'shows download progress the way a recitation download does',
      () async {
        final seen = <int?>[];
        tafsir.addListener(() => seen.add(tafsir.downloadProgress?.completed));

        await tafsir.playAyah(1, 1);

        // Half the body, then all of it, as percentages the ring reads...
        expect(seen, containsAllInOrder([50, 100]));
        expect(tafsir.downloadProgress, isNull, reason: 'cleared once playing');
        expect(tafsir.isActive, isTrue);
      },
    );

    test('a cached file shows no progress at all', () async {
      await store.ensureDownloaded('hizb one.mp3');
      final seen = <int?>[];
      tafsir.addListener(() => seen.add(tafsir.downloadProgress?.completed));

      await tafsir.playAyah(1, 1);

      expect(seen.whereType<int>(), isEmpty);
    });

    test('Pause then Play resumes the tafsir, never recitation', () async {
      await tafsir.playAyah(1, 1);
      final loadsBefore = engine.loadedPaths.length;

      await tafsir.togglePlayPause();
      expect(playback.state, PlaybackState.paused);

      await tafsir.togglePlayPause();
      expect(playback.state, PlaybackState.playing);
      expect(playback.isPlayingSegment, isTrue);
      expect(playback.tafsirReciterName, 'Sheekh Abdiqani Cayni');
      expect(engine.loadedPaths, hasLength(loadsBefore), reason: 'no reload');
      expect(playback.currentAyah, 1);
    });

    test('the service itself resumes a paused segment on play()', () async {
      // What `PlaybackStateRepository.togglePlayPause` reaches directly.
      await tafsir.playAyah(1, 1);
      await playback.pause();

      File('${tempDir.path}/001001.mp3').writeAsBytesSync([1]);
      await playback.play();

      expect(playback.isPlayingSegment, isTrue);
      expect(engine.loadedPaths, [store.fileFor('hizb one.mp3').path]);
    });

    test('Next steps to the next ayah of the tafsir', () async {
      await tafsir.playAyah(1, 1);

      await tafsir.next();

      expect(playback.currentAyah, 2);
      expect(engine.clipCalls.last, (
        const Duration(milliseconds: 76500),
        const Duration(milliseconds: 94300),
      ));
    });

    test('Next past the last recorded ayah stops', () async {
      await tafsir.playAyah(2, 1);

      await tafsir.next();

      expect(playback.state, PlaybackState.stopped);
      expect(tafsir.isActive, isFalse);
    });

    test('Previous crosses back into the end of the previous surah', () async {
      await tafsir.playAyah(2, 1);

      await tafsir.previous();

      expect(playback.currentSurah, 1);
      expect(playback.currentAyah, 3);
    });

    test('Previous at the first recorded ayah restarts it', () async {
      await tafsir.playAyah(1, 1);
      engine.clipCalls.clear();

      await tafsir.previous();

      expect(playback.currentAyah, 1);
      expect(engine.clipCalls.single.$1, const Duration(milliseconds: 56100));
    });

    test(
      'Repeat plays the ayah the set number of times, then moves on',
      () async {
        playback.queue.setAyahRepeatCount(2);
        await tafsir.playAyah(1, 1);

        engine.fireCompleted();
        await settle();
        // The second pass of 1:1 — the same span re-clipped, no reload.
        expect(playback.currentAyah, 1);
        expect(engine.clipCalls, hasLength(2));
        expect(engine.clipCalls.last.$1, const Duration(milliseconds: 56100));
        expect(engine.loadedPaths, hasLength(1));

        engine.fireCompleted();
        await settle();
        expect(playback.currentAyah, 2);
      },
    );

    test('Repeat forever never leaves the ayah', () async {
      playback.queue.setAyahRepeatCount(AudioQueue.infiniteRepeat);
      await tafsir.playAyah(1, 1);

      for (var i = 0; i < 4; i++) {
        engine.fireCompleted();
        await settle();
      }

      expect(playback.currentAyah, 1);
      expect(engine.clipCalls, hasLength(5));
      expect(playback.state, PlaybackState.playing);
    });

    test(
      'Repeat set mid-ayah counts the pass in progress as the first',
      () async {
        await tafsir.playAyah(1, 1);
        // Chosen from the player while the first pass is already playing.
        playback.queue.setAyahRepeatCount(3);

        for (var i = 0; i < 2; i++) {
          engine.fireCompleted();
          await settle();
          expect(playback.currentAyah, 1, reason: 'pass ${i + 2} of 3');
        }
        engine.fireCompleted();
        await settle();
        expect(playback.currentAyah, 2);
      },
    );

    test('Next moves on even with Repeat set', () async {
      playback.queue.setAyahRepeatCount(AudioQueue.infiniteRepeat);
      await tafsir.playAyah(1, 1);

      await tafsir.next();

      expect(playback.currentAyah, 2);
    });

    test('Speed applies to the ayah playing and carries to the next', () async {
      await tafsir.playAyah(1, 1);

      await playback.setSpeed(1.5);
      expect(engine.speedCalls.last, 1.5);
      expect(playback.speed, 1.5);

      engine.fireCompleted();
      await settle();
      expect(playback.currentAyah, 2);
      expect(engine.speedCalls.last, 1.5, reason: 're-applied to 1:2');
    });

    test('the player reads as preparing for the whole download', () async {
      final gate = Completer<void>();
      downloader.gate = gate;

      final pending = tafsir.playAyah(1, 1);
      // Past the timing lookup and into the download itself.
      while (downloader.requested.isEmpty) {
        await pump();
      }
      // Mid-download: a live session as far as the reader's controls go.
      expect(playback.state, PlaybackState.preparing);
      expect(tafsir.isActive, isTrue);

      gate.complete();
      await pending;
      expect(playback.state, PlaybackState.playing);
    });

    test(
      'reports the tapped ayah during the download, not the last one',
      () async {
        // An earlier session left 2:1 as the last ayah played.
        await tafsir.playAyah(2, 1);
        await tafsir.stop();
        expect(playback.currentSurah, 2);

        // Tafsiir on 1:1, whose file is still downloading.
        store.fileFor('hizb one.mp3').parent.createSync(recursive: true);
        final gate = Completer<void>();
        downloader.gate = gate;
        final pending = tafsir.playAyah(1, 1);
        while (downloader.requested
            .where((u) => u.path.contains('one'))
            .isEmpty) {
          await pump();
        }

        // What the reader follows while preparing: the ayah just tapped, so it
        // stays on that ayah's page instead of turning back to 2:1's.
        expect(playback.state, PlaybackState.preparing);
        expect(playback.currentSurah, 1);
        expect(playback.currentAyah, 1);

        gate.complete();
        await pending;
      },
    );

    test('a failed download puts the player back to stopped', () async {
      downloader.failuresRemaining = 1;

      await expectLater(
        tafsir.playAyah(1, 1),
        throwsA(isA<TafsirUnavailableException>()),
      );

      expect(playback.state, PlaybackState.stopped);
    });

    test('Stop mid-download clears the ring and plays nothing', () async {
      final gate = Completer<void>();
      downloader.gate = gate;

      final pending = tafsir.playAyah(1, 1);
      await pump();
      await tafsir.stop();
      gate.complete();
      await pending;

      expect(tafsir.downloadProgress, isNull);
      expect(engine.playCalls, 0);
    });
  });

  test('the published status names the tafsir reciter for the player', () async {
    final published = PlaybackStateRepository(playback);
    addTearDown(published.dispose);

    await tafsir.playAyah(1, 1);
    expect(published.value.tafsirReciterName, 'Sheekh Abdiqani Cayni');
    // The recitation reciter is untouched underneath it — the player falls back
    // to that name once tafsir stops.
    expect(published.value.reciter!.name, 'Test Reciter');

    await tafsir.stop();
    expect(published.value.tafsirReciterName, isNull);
  });

  test('recitation after tafsir is no longer segment-bound', () async {
    await tafsir.playAyah(1, 1);
    expect(playback.isPlayingSegment, isTrue);

    File('${tempDir.path}/001001.mp3').writeAsBytesSync([1]);
    playback.queue.playAt(1, 1);
    await playback.stop();
    await playback.play();

    expect(playback.isPlayingSegment, isFalse);
    expect(playback.duration, Duration.zero);
  });

  // The system media notification drives tafsir through the very same
  // controller the mini player does — see QuranAudioHandler.
  group('the system media controls while tafsir is active', () {
    Future<QuranAudioHandler> buildHandler() async {
      SharedPreferences.setMockInitialValues({});
      final repo = PlaybackStateRepository(playback);
      return QuranAudioHandler(
        playbackState: repo,
        downloads: buildTestAudioDownloadController(
          quranMetadata: metadata,
          playback: playback,
          playbackState: repo,
          appSettings: AppSettings(await SharedPreferences.getInstance()),
        ),
        metadata: metadata,
        tafsir: tafsir,
      );
    }

    test('describe the tafsir, not the recitation reciter', () async {
      final handler = await buildHandler();
      await tafsir.playAyah(1, 2);
      await settle();

      final item = handler.mediaItem.value!;
      expect(item.title, 'Surah 1, Ayah 2');
      expect(item.artist, 'Sheekh Abdiqani Cayni (Tafsir)');
      await handler.close();
    });

    test('Next and Previous step through the tafsir', () async {
      final handler = await buildHandler();
      await tafsir.playAyah(1, 1);

      await handler.skipToNext();
      await settle();
      expect(playback.currentAyah, 2);
      expect(playback.isPlayingSegment, isTrue);
      expect(handler.mediaItem.value!.title, 'Surah 1, Ayah 2');

      await handler.skipToPrevious();
      await settle();
      expect(playback.currentAyah, 1);
      expect(playback.isPlayingSegment, isTrue);
      await handler.close();
    });

    test('pause and play resume the tafsir in place', () async {
      final handler = await buildHandler();
      await tafsir.playAyah(1, 1);

      await handler.pause();
      expect(playback.state, PlaybackState.paused);
      await handler.play();
      await settle();

      expect(playback.state, PlaybackState.playing);
      expect(playback.isPlayingSegment, isTrue, reason: 'not recitation');
      expect(engine.loadedPaths, hasLength(1), reason: 'resumed, not reloaded');
      await handler.close();
    });

    test('stay up between two ayahs while the next file downloads', () async {
      final handler = await buildHandler();
      await tafsir.playAyah(1, 2);
      final gate = downloader.gate = Completer<void>();

      engine.fireCompleted();
      await settle();

      expect(playback.state, isNot(PlaybackState.playing));
      final state = handler.playbackState.value;
      expect(state.processingState, isNot(media.AudioProcessingState.idle));
      expect(state.playing, isTrue, reason: 'kept in the foreground');

      gate.complete();
      await settle();
      expect(playback.currentAyah, 3);
      expect(handler.mediaItem.value!.title, 'Surah 1, Ayah 3');
      await handler.close();
    });

    test('Stop ends the session and cancels continuation', () async {
      final handler = await buildHandler();
      await tafsir.playAyah(1, 1);

      await handler.stop();
      engine.fireCompleted();
      await settle();

      expect(tafsir.isActive, isFalse);
      expect(playback.state, PlaybackState.stopped);
      expect(
        handler.playbackState.value.processingState,
        media.AudioProcessingState.idle,
      );
      await handler.close();
    });
  });

  group('a per-ayah sheikh', () {
    const dirir = TafsirReciter(id: 201, name: 'Sheekh Mohamed Dirir');
    late TafsirPlaybackController perAyah;

    setUp(() async {
      perAyah = TafsirPlaybackController(
        playback: playback,
        timings: timings,
        store: store,
        perAyahReciters: {
          dirir: TafsirAudioStore(
            directory: Directory('${tempDir.path}/dirir'),
            client: downloader,
            config: TafsirAudioConfig(
              baseUrl: Uri.parse(
                'https://example.test/Tafsiir/sheikh_mohamed_dirir',
              ),
            ),
            maxAttempts: 1,
            retryBackoff: Duration.zero,
          ),
        },
      );
      await perAyah.selectReciter(dirir);
    });

    tearDown(() => perAyah.stop());

    test('a chosen Sheikh is reported, so it can be remembered', () async {
      final chosen = <int>[];
      final remembering = TafsirPlaybackController(
        playback: playback,
        timings: timings,
        store: store,
        perAyahReciters: {dirir: store},
        onReciterChosen: (reciter) => chosen.add(reciter.id),
      );

      await remembering.selectReciter(dirir);
      await remembering.selectReciter(dirir);

      expect(chosen, [201]);
    });

    test('is offered after the timed sheikhs', () async {
      expect(await perAyah.reciters(), [
        const TafsirReciter(
          id: TafsirReciterTable.abdiqaniCayniId,
          name: TafsirReciterTable.abdiqaniCayniName,
        ),
        dirir,
      ]);
    });

    test('plays the ayah\'s own file, start to end', () async {
      await perAyah.playAyah(2, 3);

      expect(
        downloader.requested.last.toString(),
        'https://example.test/Tafsiir/sheikh_mohamed_dirir/002003.mp3',
      );
      expect(engine.clipCalls.last, (Duration.zero, null));
      expect(playback.state, PlaybackState.playing);
      expect(perAyah.currentTiming!.fileName, '002003.mp3');
    });

    test('an ayah past the end of its surah is not available', () async {
      await expectLater(
        perAyah.playAyah(1, 8),
        throwsA(isA<TafsirUnavailableException>()),
      );
      expect(downloader.requested, isEmpty);
    });

    test('continues into the next surah when one ends', () async {
      await perAyah.playAyah(1, 7);
      engine.fireCompleted();
      await settle();

      expect(downloader.requested.last.pathSegments.last, '002001.mp3');
      expect(perAyah.currentTiming!.surahNumber, 2);
    });

    test('Previous steps back across a surah boundary', () async {
      await perAyah.playAyah(2, 1);
      await perAyah.previous();

      expect(downloader.requested.last.pathSegments.last, '001007.mp3');
    });

    test('stops after the last ayah of the Qur\'an', () async {
      await perAyah.playAyah(114, 6);
      engine.fireCompleted();
      await settle();

      expect(perAyah.isActive, isFalse);
      expect(playback.state, PlaybackState.stopped);
    });

    test('Sheekh Abdiqani still plays his timed span', () async {
      await perAyah.selectReciter(
        const TafsirReciter(
          id: TafsirReciterTable.abdiqaniCayniId,
          name: TafsirReciterTable.abdiqaniCayniName,
        ),
      );
      await perAyah.playAyah(1, 2);

      expect(downloader.requested.last.pathSegments.last, 'hizb one.mp3');
      expect(engine.clipCalls.last, (
        const Duration(milliseconds: 76500),
        const Duration(milliseconds: 94300),
      ));
    });
  });
  test('a timed sheikh with a store of his own plays from it', () async {
    const salah = TafsirReciter(
      id: TafsirReciterTable.aliMohamedSalahId,
      name: TafsirReciterTable.aliMohamedSalahName,
    );
    await timings.ensureReciter(id: salah.id, name: salah.name);
    await timings.insertMissing(
      reciterId: salah.id,
      timings: const [
        TafsirTiming(
          fileName: '1.opus',
          surahNumber: 1,
          ayahNumber: 2,
          startMs: 5000,
          endMs: 9000,
        ),
      ],
    );
    final own = TafsirPlaybackController(
      playback: playback,
      timings: timings,
      store: store,
      timedStores: {
        salah.id: TafsirAudioStore(
          directory: Directory('${tempDir.path}/salah'),
          client: downloader,
          config: TafsirAudioConfig(
            baseUrl: Uri.parse('https://example.test/Tafsiir/8'),
          ),
          maxAttempts: 1,
          retryBackoff: Duration.zero,
        ),
      },
    );
    await own.selectReciter(salah);
    await own.playAyah(1, 2);

    expect(
      downloader.requested.last.toString(),
      'https://example.test/Tafsiir/8/1.opus',
    );
    expect(engine.clipCalls.last, (
      const Duration(seconds: 5),
      const Duration(seconds: 9),
    ));
    await own.stop();
  });

  group('a per-ayah sheikh and the download amount', () {
    const dirir = TafsirReciter(id: 201, name: 'Sheekh Mohamed Dirir');
    late TafsirPlaybackController perAyah;

    setUp(() async {
      perAyah = TafsirPlaybackController(
        playback: playback,
        timings: timings,
        store: store,
        downloadAmount: () => DownloadAmount.surahs,
        perAyahReciters: {
          dirir: TafsirAudioStore(
            directory: Directory('${tempDir.path}/dirir'),
            client: downloader,
            config: TafsirAudioConfig(
              baseUrl: Uri.parse(
                'https://example.test/Tafsiir/sheikh_mohamed_dirir',
              ),
            ),
            maxAttempts: 1,
            retryBackoff: Duration.zero,
          ),
        },
      );
      await perAyah.selectReciter(dirir);
    });

    tearDown(() => perAyah.stop());

    List<String> fetched() => [
      for (final url in downloader.requested) url.pathSegments.last,
    ];

    test(
      'plays the chosen ayah first, then fetches the rest of its range',
      () async {
        await perAyah.playAyah(1, 3);
        expect(fetched(), ['001003.mp3']);
        expect(playback.state, PlaybackState.playing);

        await settle();
        // The ayahs after it first, the way playback will reach them.
        expect(fetched(), [
          '001003.mp3',
          '001004.mp3',
          '001005.mp3',
          '001006.mp3',
          '001007.mp3',
          '001001.mp3',
          '001002.mp3',
        ]);
      },
    );

    test('moving past the range fetches the next one', () async {
      await perAyah.playAyah(1, 7);
      await settle();
      downloader.requested.clear();

      engine.fireCompleted();
      await settle();

      expect(fetched(), [
        '002001.mp3',
        '002002.mp3',
        '002003.mp3',
        '002004.mp3',
        '002005.mp3',
      ]);
    });

    test('stopping ends the background downloads', () async {
      await perAyah.playAyah(1, 3);
      final gate = downloader.gate = Completer<void>();
      await pump();
      await perAyah.stop();
      gate.complete();
      await settle();

      // At most the one already on the wire when Stop landed.
      expect(fetched().length, lessThanOrEqualTo(2));
    });

    test('Sheekh Abdiqani downloads only the file holding the ayah', () async {
      await perAyah.selectReciter(
        const TafsirReciter(
          id: TafsirReciterTable.abdiqaniCayniId,
          name: TafsirReciterTable.abdiqaniCayniName,
        ),
      );
      await perAyah.playAyah(1, 1);
      await settle();

      expect(fetched(), ['hizb one.mp3']);
    });
  });

  // Several sheikhs: each explains an ayah as many times as his entry says,
  // then the next does, and only after the last does the ayah change.
  group('several sheikhs', () {
    const first = TafsirReciter(
      id: TafsirReciterTable.abdiqaniCayniId,
      name: TafsirReciterTable.abdiqaniCayniName,
    );
    const second = TafsirReciter(id: 9, name: 'Sheekh Second');

    setUp(() async {
      await timings.ensureReciter(id: second.id, name: second.name);
      Future<void> insert(int surah, int ayah, int start, int end) =>
          db.insert(TafsirTimingTable.name, {
            TafsirTimingTable.columnReciterId: second.id,
            TafsirTimingTable.columnFileName: 'second.mp3',
            TafsirTimingTable.columnSurahNumber: surah,
            TafsirTimingTable.columnAyahNumber: ayah,
            TafsirTimingTable.columnStartMs: start,
            TafsirTimingTable.columnEndMs: end,
          });
      await insert(1, 1, 100, 200);
      await insert(1, 2, 200, 300);
    });

    /// Who is sounding, and which ayah and pass: "<id>@<ayah>#<pass>".
    String at() =>
        '${tafsir.reciterId}@${playback.currentAyah}#${tafsir.voicePass}';

    Future<void> finishPass() async {
      engine.fireCompleted();
      await settle();
    }

    test('plays each sheikh his count of times before the next ayah', () async {
      await tafsir.setLineup(const [
        TafsirLineupEntry(first, 2),
        TafsirLineupEntry(second, 3),
      ]);
      await tafsir.playAyah(1, 1);

      final seen = [at()];
      for (var i = 0; i < 5; i++) {
        await finishPass();
        seen.add(at());
      }

      expect(seen, ['1@1#1', '1@1#2', '9@1#1', '9@1#2', '9@1#3', '1@2#1']);
    });

    test('a sheikh without the ayah is skipped for it', () async {
      await tafsir.setLineup(const [
        TafsirLineupEntry(second),
        TafsirLineupEntry(first),
      ]);
      // 1:3 exists only for Sheekh Abdiqani.
      await tafsir.playAyah(1, 3);
      expect(tafsir.reciterId, first.id);
    });

    test('Pause and Play resume the same pass, not the sequence', () async {
      await tafsir.setLineup(const [
        TafsirLineupEntry(first, 2),
        TafsirLineupEntry(second),
      ]);
      await tafsir.playAyah(1, 1);
      await finishPass();
      expect(at(), '1@1#2');

      await tafsir.togglePlayPause();
      expect(playback.state, PlaybackState.paused);
      expect(at(), '1@1#2');
      await tafsir.togglePlayPause();
      expect(playback.state, PlaybackState.playing);
      expect(at(), '1@1#2');

      await finishPass();
      expect(at(), '9@1#1');
    });

    test('Next goes to the next ayah, from the first sheikh', () async {
      await tafsir.setLineup(const [
        TafsirLineupEntry(first, 2),
        TafsirLineupEntry(second, 2),
      ]);
      await tafsir.playAyah(1, 1);
      await finishPass();
      await finishPass();
      expect(at(), '9@1#1');

      await tafsir.next();
      expect(at(), '1@2#1');
    });

    test('Previous goes to the previous ayah, from the first sheikh', () async {
      await tafsir.setLineup(const [
        TafsirLineupEntry(first),
        TafsirLineupEntry(second, 2),
      ]);
      await tafsir.playAyah(1, 2);
      await finishPass();
      expect(at(), '9@2#1');

      await tafsir.previous();
      expect(at(), '1@1#1');
    });

    test('Repeat is how many times each sheikh explains the ayah', () async {
      playback.queue.setAyahRepeatCount(2);
      await tafsir.setLineup(const [
        TafsirLineupEntry(first),
        TafsirLineupEntry(second),
      ]);
      await tafsir.playAyah(1, 1);

      final seen = [at()];
      for (var i = 0; i < 4; i++) {
        await finishPass();
        seen.add(at());
      }

      expect(seen, ['1@1#1', '1@1#2', '9@1#1', '9@1#2', '1@2#1']);
    });

    test('Repeat forever goes round the lineup on the ayah', () async {
      playback.queue.setAyahRepeatCount(AudioQueue.infiniteRepeat);
      await tafsir.setLineup(const [
        TafsirLineupEntry(first),
        TafsirLineupEntry(second),
      ]);
      await tafsir.playAyah(1, 1);

      final seen = [at()];
      for (var i = 0; i < 4; i++) {
        await finishPass();
        seen.add(at());
      }

      expect(seen, ['1@1#1', '9@1#1', '1@1#1', '9@1#1', '1@1#1']);
    });

    test('a lineup change mid-ayah restarts it from the new first', () async {
      await tafsir.playAyah(1, 1);
      await tafsir.setLineup(const [
        TafsirLineupEntry(second),
        TafsirLineupEntry(first),
      ]);
      expect(at(), '9@1#1');
    });

    test('one sheikh with a lineup of one behaves as before', () async {
      await tafsir.setLineup(const [TafsirLineupEntry(first)]);
      await tafsir.playAyah(1, 1);
      await finishPass();
      expect(at(), '1@2#1');
    });

    test('the lineup is reported for saving', () async {
      List<TafsirLineupEntry>? saved;
      final remembering = TafsirPlaybackController(
        playback: playback,
        timings: timings,
        store: store,
        onLineupChosen: (lineup) => saved = lineup,
      );
      await remembering.setLineup(const [
        TafsirLineupEntry(first, 2),
        TafsirLineupEntry(second, 4),
      ]);
      expect(saved, const [
        TafsirLineupEntry(first, 2),
        TafsirLineupEntry(second, 4),
      ]);
    });
  });
}
