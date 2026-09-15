// The translation cache table, against a real SQLite database — schema and the
// put/get round-trip.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:quran_app/core/database/app_database.dart';
import 'package:quran_app/features/translation/data/translation_cache_data_source.dart';
import 'package:quran_app/features/translation/data/translation_cache_table.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  late Directory tempDir;
  late Database db;
  late TranslationCacheDataSource cache;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('quran_tx_cache_test');
    db = await AppDatabase.open(
      migrations: [...TranslationCacheTable.migrations],
      path: p.join(tempDir.path, 'user.db'),
    );
    cache = TranslationCacheDataSource(db);
  });

  tearDown(() async {
    if (db.isOpen) await db.close();
    tempDir.deleteSync(recursive: true);
  });

  test('schema is created at version 6', () async {
    expect(await db.getVersion(), 6);
  });

  test('v6 drops the retired QuranEnc Somali edition', () async {
    await db.insert(TranslationCacheTable.name, {
      TranslationCacheTable.columnEdition: 'somali_yacob',
      TranslationCacheTable.columnSura: 1,
      TranslationCacheTable.columnPayload: '[]',
      TranslationCacheTable.columnFetchedAt: 0,
    });
    await db.insert(TranslationCacheTable.name, {
      TranslationCacheTable.columnEdition: 'english_saheeh',
      TranslationCacheTable.columnSura: 1,
      TranslationCacheTable.columnPayload: '[]',
      TranslationCacheTable.columnFetchedAt: 0,
    });

    // Re-run the migration batch the way an upgrade from v5 would.
    for (final statement
        in TranslationCacheTable.migrations
            .firstWhere((m) => m.version == 6)
            .statements) {
      await db.execute(statement);
    }

    final rows = await db.query(TranslationCacheTable.name);
    expect(rows.map((r) => r[TranslationCacheTable.columnEdition]), [
      'english_saheeh',
    ]);
  });

  test('a stored payload is read back', () async {
    await cache.putSurah('english_saheeh', 2, '[{"a":1}]');
    final row = await cache.getSurah('english_saheeh', 2);
    expect(row, isNotNull);
    expect(row!.payload, '[{"a":1}]');
  });

  test('putSurah replaces an existing row for the same edition/sura', () async {
    await cache.putSurah('english_saheeh', 2, 'old');
    await cache.putSurah('english_saheeh', 2, 'new');
    final row = await cache.getSurah('english_saheeh', 2);
    expect(row!.payload, 'new');
  });

  test('a surah that was never cached reads back null', () async {
    expect(await cache.getSurah('english_saheeh', 3), isNull);
  });
}
