// The audio download registry, exercised against a real SQLite database
// rather than a stand-in — the schema and its unique constraint. See
// tag_repository_test.dart for why this runs outside testWidgets.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:quran_app/core/database/app_database.dart';
import 'package:quran_app/features/audio/data/audio_download_database_data_source.dart';
import 'package:quran_app/features/audio/data/audio_download_repository_impl.dart';
import 'package:quran_app/features/audio/data/audio_download_table.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  late Directory tempDir;
  late Database db;
  late AudioDownloadRepositoryImpl repository;

  String dbPath([String name = 'user.db']) => p.join(tempDir.path, name);

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp(
      'quran_audio_downloads_test',
    );
    db = await AppDatabase.open(
      migrations: AudioDownloadTable.migrations,
      path: dbPath(),
    );
    repository = AudioDownloadRepositoryImpl(
      AudioDownloadDatabaseDataSource(db),
    );
  });

  tearDown(() async {
    if (db.isOpen) await db.close();
    tempDir.deleteSync(recursive: true);
  });

  group('schema', () {
    test('is created at the latest declared version', () async {
      expect(await db.getVersion(), 3);
    });
  });

  group('downloadedFileNames', () {
    test('is empty when nothing has been recorded', () async {
      final found = await repository.downloadedFileNames(
        reciterId: 1,
        fileNames: ['001001.mp3', '001002.mp3'],
      );
      expect(found, isEmpty);
    });

    test('returns only the names actually recorded for that reciter', () async {
      await repository.recordDownloaded(reciterId: 1, fileName: '001001.mp3');
      await repository.recordDownloaded(reciterId: 1, fileName: '001002.mp3');

      final found = await repository.downloadedFileNames(
        reciterId: 1,
        fileNames: ['001001.mp3', '001002.mp3', '001003.mp3'],
      );
      expect(found, {'001001.mp3', '001002.mp3'});
    });

    test('never crosses reciters', () async {
      await repository.recordDownloaded(reciterId: 1, fileName: '001001.mp3');

      final found = await repository.downloadedFileNames(
        reciterId: 2,
        fileNames: ['001001.mp3'],
      );
      expect(found, isEmpty);
    });

    test('handles a query wider than one SQL parameter batch', () async {
      // 1200 names crosses the data source's own 500-per-query batching
      // threshold twice, so this exercises three separate query round-trips
      // inside downloadedFileNames — one recorded name planted in each.
      final names = [for (var i = 0; i < 1200; i++) 'file_$i.mp3'];
      final recorded = {names[0], names[600], names[1199]};
      for (final name in recorded) {
        await repository.recordDownloaded(reciterId: 1, fileName: name);
      }

      final found = await repository.downloadedFileNames(
        reciterId: 1,
        fileNames: names,
      );
      expect(found, recorded);
    });
  });

  group('recordDownloaded', () {
    test('recording the same reciter/file pair twice stays one row', () async {
      await repository.recordDownloaded(reciterId: 1, fileName: '001001.mp3');
      await repository.recordDownloaded(reciterId: 1, fileName: '001001.mp3');

      final rows = await db.query(AudioDownloadTable.name);
      expect(rows, hasLength(1));
    });
  });

  group('reciterIdsWithDownloads', () {
    test('is empty when nothing has been recorded', () async {
      expect(await repository.reciterIdsWithDownloads(), isEmpty);
    });

    test(
      'returns one id per reciter with at least one download, not one per file',
      () async {
        await repository.recordDownloaded(reciterId: 1, fileName: '001001.mp3');
        await repository.recordDownloaded(reciterId: 1, fileName: '001002.mp3');
        await repository.recordDownloaded(reciterId: 2, fileName: '001001.mp3');

        expect(await repository.reciterIdsWithDownloads(), {1, 2});
      },
    );
  });
}
