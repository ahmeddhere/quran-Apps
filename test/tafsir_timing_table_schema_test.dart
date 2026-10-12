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
    expect(reciters.single['id'], TafsirReciterTable.aliMohamedSalahId);
    expect(reciters.single['name'], 'Sheekh Ali Mohamed Salah');

    final row = {
      'reciter_id': TafsirReciterTable.aliMohamedSalahId,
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
}
