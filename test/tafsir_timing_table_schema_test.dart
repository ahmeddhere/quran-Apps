import 'package:flutter_test/flutter_test.dart';
import 'package:quran_app/core/database/app_database.dart';
import 'package:quran_app/features/audio/data/tafsir_timing_table.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  test('tafsir tables are created and enforce their constraints', () async {
    final db = await AppDatabase.open(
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

    // Seeded by the v12 migration — nothing inserts him at runtime.
    final reciters = await db.query(TafsirReciterTable.name);
    expect(reciters.single['id'], TafsirReciterTable.abdiqaniCayniId);
    expect(reciters.single['name'], 'Sheekh Abdiqani Cayni');

    final row = {
      'reciter_id': TafsirReciterTable.abdiqaniCayniId,
      'file_name': '001.mp3',
      'surah_number': 1,
      'ayah_number': 1,
      'start_ms': 0,
      'end_ms': 4200,
    };
    await db.insert(TafsirTimingTable.name, row);

    // Same reciter/file/ayah twice is rejected.
    expect(
      () => db.insert(TafsirTimingTable.name, row),
      throwsA(isA<DatabaseException>()),
    );
    // A timing for a reciter that does not exist is rejected.
    expect(
      () => db.insert(TafsirTimingTable.name, {...row, 'reciter_id': 99}),
      throwsA(isA<DatabaseException>()),
    );

    final read = await db.query(
      TafsirTimingTable.name,
      orderBy: TafsirTimingTable.orderByPosition,
    );
    expect(read.single['end_ms'], 4200);

    await db.close();
  });

  test(
    'a device that has the sheikh under his first name is put right',
    () async {
      // As a device seeded before the rename holds him.
      final db = await databaseFactoryFfi.openDatabase(inMemoryDatabasePath);
      await db.execute(
        'CREATE TABLE ${TafsirReciterTable.name} (id INTEGER PRIMARY KEY, '
        'name TEXT NOT NULL)',
      );
      await db.insert(TafsirReciterTable.name, {
        'id': TafsirReciterTable.abdiqaniCayniId,
        'name': 'Sheekh Ali Mohamed Salah',
      });
      final rename = TafsirReciterTable.migrations.singleWhere(
        (m) => m.version == 20,
      );
      for (final statement in rename.statements) {
        await db.execute(statement);
      }
      final reciters = await db.query(TafsirReciterTable.name);
      expect(reciters.single['name'], 'Sheekh Abdiqani Cayni');
      await db.close();
    },
  );
}
