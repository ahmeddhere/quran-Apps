import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:quran_app/core/audio/audio_format_policy.dart';
import 'package:quran_app/core/database/app_database.dart';
import 'package:quran_app/features/audio/data/tafsir_audio_config.dart';
import 'package:quran_app/features/audio/data/tafsir_audio_store.dart';
import 'package:quran_app/features/audio/data/tafsir_download_manager.dart';
import 'package:quran_app/features/audio/data/tafsir_timing_database_data_source.dart';
import 'package:quran_app/features/audio/data/tafsir_timing_table.dart';
import 'package:quran_app/features/audio/domain/ayah_position.dart';
import 'package:quran_app/features/audio/domain/free_space_provider.dart';
import 'package:quran_app/features/audio/domain/insufficient_storage_exception.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// A stand-in for the tafsir server: serves every file as a few bytes, fails
/// the files it is told to, and can hold a download open part-way through.
class _FakeServer extends http.BaseClient {
  final List<String> requested = [];
  final Set<String> missing = {};
  Uint8List bytes = Uint8List.fromList(List.filled(8, 7));

  /// When set, the body stops after its first chunk until this completes — a
  /// download still in progress, for a Stop to land on.
  Completer<void>? holdMidway;

  /// Times to cut the connection after the first chunk (a dropped network).
  int dropsLeft = 0;
  final List<String?> ranges = [];

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    final name = request.url.pathSegments.last;
    requested.add(name);
    if (missing.any((m) => _stem(m) == _stem(name))) {
      return http.StreamedResponse(const Stream.empty(), 404);
    }
    final half = bytes.length ~/ 2;
    ranges.add(request.headers['Range']);
    if (request.headers['Range'] case final range?) {
      final from = int.parse(RegExp(r'\d+').firstMatch(range)!.group(0)!);
      return http.StreamedResponse(
        Stream.value(bytes.sublist(from)),
        206,
        contentLength: bytes.length - from,
      );
    }
    if (dropsLeft > 0) {
      dropsLeft--;
      Stream<List<int>> cut() async* {
        yield bytes.sublist(0, half);
      }

      return http.StreamedResponse(cut(), 200, contentLength: bytes.length);
    }
    final hold = holdMidway;
    Stream<List<int>> body() async* {
      yield bytes.sublist(0, half);
      if (hold != null) await hold.future;
      yield bytes.sublist(half);
    }

    return http.StreamedResponse(body(), 200, contentLength: bytes.length);
  }
}

class _FixedFreeSpace implements FreeSpaceProvider {
  int bytes;
  _FixedFreeSpace(this.bytes);

  @override
  Future<int> freeBytesAt(String path) async => bytes;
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
  late _FakeServer server;
  late TafsirAudioStore store;
  late _FixedFreeSpace freeSpace;
  late TafsirDownloadManager manager;

  setUp(() async {
    tempDir = Directory.systemTemp.createTempSync('tafsir_download_test');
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
    final timings = TafsirTimingDatabaseDataSource(db);
    await timings.ensureReciter(
      id: TafsirReciterTable.abdiqaniCayniId,
      name: TafsirReciterTable.abdiqaniCayniName,
    );
    Future<void> insert(String file, int surah, int ayah) =>
        db.insert(TafsirTimingTable.name, {
          TafsirTimingTable.columnReciterId: TafsirReciterTable.abdiqaniCayniId,
          TafsirTimingTable.columnFileName: file,
          TafsirTimingTable.columnSurahNumber: surah,
          TafsirTimingTable.columnAyahNumber: ayah,
          TafsirTimingTable.columnStartMs: ayah * 1000,
          TafsirTimingTable.columnEndMs: ayah * 1000 + 900,
        });
    // Inserted out of order, and hizb 10 sorts after hizb 2 by its ayahs,
    // not by its name.
    await insert('Tafsiirka_Xisbiga_10-aad.mp3', 3, 1);
    await insert('Tafsiirka_Xisbiga_10-aad.mp3', 3, 5);
    await insert('Tafsiirka_Xisbiga_1-aad.mp3', 1, 1);
    await insert('Tafsiirka_Xisbiga_1-aad.mp3', 2, 20);
    await insert('Tafsiirka_Xisbiga_2-aad.mp3', 2, 25);
    await insert('Tafsiirka_Xisbiga_2-aad.mp3', 2, 141);

    server = _FakeServer();
    store = TafsirAudioStore(
      directory: Directory('${tempDir.path}/tafsir'),
      client: server,
      config: TafsirAudioConfig(
        baseUrl: Uri.parse('https://example.test/Tafsiir/Sh_Abdiqani_Cayni'),
      ),
      retryBackoff: Duration.zero,
    );
    freeSpace = _FixedFreeSpace(1 << 40);
    manager = TafsirDownloadManager(
      store: store,
      timings: timings,
      freeSpace: freeSpace,
    );
  });

  tearDown(() async {
    await db.close();
    if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
  });

  test('lists every part in Mushaf order with the ayahs it covers', () async {
    await manager.refresh();

    final parts = manager.parts!;
    expect(parts.map((p) => p.number), [1, 2, 10]);
    expect(parts[0].first, const AyahPosition(1, 1));
    expect(parts[0].last, const AyahPosition(2, 20));
    expect(parts[2].first, const AyahPosition(3, 1));
    expect(parts[2].last, const AyahPosition(3, 5));
    expect(manager.downloadedCount, 0);
  });

  test(
    'download all fetches every part and skips ones already there',
    () async {
      await manager.refresh();
      await manager.downloadPart(manager.parts![1]);
      server.requested.clear();

      await manager.downloadAll();

      expect(server.requested, [
        'Tafsiirka_Xisbiga_1-aad.mp3',
        'Tafsiirka_Xisbiga_10-aad.mp3',
      ]);
      expect(manager.downloadedCount, 3);
      expect(manager.remainingParts, isEmpty);
      expect(manager.isBusy, isFalse);
      for (final part in manager.parts!) {
        expect(await store.isDownloaded(part.fileName), isTrue);
      }
    },
  );

  test(
    'a failed part stops the run, keeps what finished, and says why',
    () async {
      await manager.refresh();
      server.missing.add('Tafsiirka_Xisbiga_2-aad.mp3');

      await expectLater(
        manager.downloadAll(),
        throwsA(
          isA<TafsirDownloadException>().having(
            (e) => e.reason,
            'reason',
            TafsirDownloadFailure.notOnServer,
          ),
        ),
      );

      expect(manager.downloadedCount, 1, reason: 'part 1 finished first');
      expect(manager.lastFailure, TafsirDownloadFailure.notOnServer);
      expect(manager.isBusy, isFalse);
      expect(
        server.requested,
        isNot(contains('Tafsiirka_Xisbiga_10-aad.mp3')),
        reason: 'nothing after the failed part is attempted',
      );

      // Running it again resumes at the part that failed.
      server.missing.clear();
      server.requested.clear();
      await manager.downloadAll();
      expect(server.requested.first, 'Tafsiirka_Xisbiga_2-aad.mp3');
      expect(manager.remainingParts, isEmpty);
      expect(manager.lastFailure, isNull);
    },
  );

  test('a dropped connection resumes from the bytes already saved', () async {
    await manager.refresh();
    server.dropsLeft = 1;

    await manager.downloadPart(manager.parts![0]);

    expect(manager.isDownloaded(manager.parts![0]), isTrue);
    expect(server.ranges, [null, 'bytes=4-'], reason: 'second try resumes');
    final file = store.fileFor(manager.parts![0].fileName);
    expect(await file.readAsBytes(), server.bytes);
  });

  test('stop cancels mid-file and leaves no partial file behind', () async {
    await manager.refresh();
    final hold = Completer<void>();
    server.holdMidway = hold;

    final run = manager.downloadAll();
    await pumpEventQueue();
    expect(manager.currentFile, 'Tafsiirka_Xisbiga_1-aad.mp3');
    expect(manager.isDownloadingAll, isTrue);

    manager.cancel();
    hold.complete();
    await run;

    expect(manager.isBusy, isFalse);
    expect(manager.downloadedCount, 0);
    expect(server.requested, ['Tafsiirka_Xisbiga_1-aad.mp3']);
    final leftovers = store.directory.existsSync()
        ? store.directory.listSync()
        : const <FileSystemEntity>[];
    expect(leftovers, isEmpty, reason: 'the .part is removed on cancel');
  });

  test('refuses to start when the phone cannot hold the rest', () async {
    await manager.refresh();
    freeSpace.bytes = TafsirDownloadManager.approxPartBytes;

    await expectLater(
      manager.ensureSpaceForAll(),
      throwsA(isA<InsufficientStorageException>()),
    );
  });

  test('delete all removes every downloaded part', () async {
    await manager.refresh();
    await manager.downloadAll();
    expect(await manager.downloadedBytes(), greaterThan(0));

    await manager.deleteAll();

    expect(manager.downloadedCount, 0);
    for (final part in manager.parts!) {
      expect(await store.isDownloaded(part.fileName), isFalse);
    }
  });

  test('refresh notices a part the Tafsiir button downloaded itself', () async {
    await manager.refresh();
    await store.ensureDownloaded('Tafsiirka_Xisbiga_2-aad.mp3');

    await manager.refresh();

    expect(manager.isDownloaded(manager.parts![1]), isTrue);
    expect(manager.downloadedCount, 1);
  });
}

/// A file name without its extension: a file listed as missing is missing
/// in every format the app may ask for.
String _stem(String name) => name.substring(0, name.lastIndexOf('.'));
