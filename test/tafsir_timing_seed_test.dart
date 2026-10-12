import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:quran_app/core/database/app_database.dart';
import 'package:quran_app/features/audio/data/tafsir_timing_database_data_source.dart';
import 'package:quran_app/features/audio/data/tafsir_timing_seed_data.dart';
import 'package:quran_app/features/audio/data/tafsir_timing_table.dart';
import 'package:quran_app/features/audio/domain/tafsir_timing.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// The tafsir timings live only in the user database, put there by migration
/// v13 from the generated seed — no timing file in assets. These tests check
/// what that migration leaves in `tafsir_timings`.
void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  const reciter = TafsirReciterTable.aliMohamedSalahId;
  final allMigrations = [
    ...TafsirReciterTable.migrations,
    ...TafsirTimingTable.migrations,
  ];

  late Database db;
  late TafsirTimingDatabaseDataSource timings;

  setUp(() async {
    db = await AppDatabase.open(
      migrations: allMigrations,
      path: inMemoryDatabasePath,
    );
    timings = TafsirTimingDatabaseDataSource(db);
  });

  tearDown(() => db.close());

  test('the seed carries every record of the timing file', () {
    expect(tafsirTimingSeedRecordCount, 6239);
  });

  test('a new database holds every timing, for the one reciter', () async {
    // 6239 records; 4 repeat a (file, surah, ayah) already there — the
    // table's unique key keeps the first of each.
    expect(await timings.countForReciter(reciter), 6235);
    expect(
      await timings.countRecitersNamed(TafsirReciterTable.aliMohamedSalahName),
      1,
    );
    final others = await db.query(
      TafsirTimingTable.name,
      where: '${TafsirTimingTable.columnReciterId} != ?',
      whereArgs: [reciter],
    );
    expect(others, isEmpty);
  });

  test('covers all 60 hizb files', () async {
    expect(await timings.fileNamesForReciter(reciter), {
      for (var hizb = 1; hizb <= 60; hizb++) 'Tafsiirka_Xisbiga_$hizb-aad.mp3',
    });
  });

  test('stores the timings exactly as written', () async {
    Future<TafsirTiming?> at(int surah, int ayah) => timings.timingFor(
      reciterId: reciter,
      surahNumber: surah,
      ayahNumber: ayah,
    );

    expect(
      await at(1, 1),
      const TafsirTiming(
        fileName: 'Tafsiirka_Xisbiga_1-aad.mp3',
        surahNumber: 1,
        ayahNumber: 1,
        startMs: 56100,
        endMs: 76500,
      ),
    );
    expect((await at(36, 2))!.fileName, 'Tafsiirka_Xisbiga_44-aad.mp3');
    expect((await at(20, 118))!.startMs, 3600100);
    expect((await at(55, 65))!.startMs, 1209028);
    // Left out of the file on purpose.
    expect(await at(96, 19), isNull);
    // Two spans for 26:204 in the same file: the first is kept.
    expect((await at(26, 204))!.startMs, 1231500);
  });

  test(
    'a span that ends before it starts is stored but never played',
    () async {
      // A source file could in principle carry a row like this; insert one
      // directly since the seed itself no longer has such a row.
      // Surah 96, ayah 19 is left out of the seed on purpose (see below), so
      // this is the only row that could match it.
      await timings.insertMissing(
        reciterId: reciter,
        timings: const [
          TafsirTiming(
            fileName: 'Tafsiirka_Xisbiga_1-aad.mp3',
            surahNumber: 96,
            ayahNumber: 19,
            startMs: 99999,
            endMs: 1,
          ),
        ],
      );
      // It is in the table exactly as written...
      final stored = await db.query(
        TafsirTimingTable.name,
        where:
            '${TafsirTimingTable.columnSurahNumber} = 96 AND '
            '${TafsirTimingTable.columnAyahNumber} = 19',
      );
      expect(stored.single[TafsirTimingTable.columnEndMs], 1);
      // ...but playback treats it as no timing.
      expect(
        await timings.timingFor(
          reciterId: reciter,
          surahNumber: 96,
          ayahNumber: 19,
        ),
        isNull,
      );
    },
  );

  test('a phone with an older set ends up with only the new one', () async {
    final dir = Directory.systemTemp.createTempSync('tafsir_seed_upgrade');
    addTearDown(() => dir.deleteSync(recursive: true));
    final path = '${dir.path}/quran_user.db';

    // The app as it was: schema and reciter, but timings from the old import,
    // keyed on a file name the server no longer has.
    final before = await AppDatabase.open(
      migrations: allMigrations
          .where((m) => m.version < TafsirTimingTable.seedVersion)
          .toList(),
      path: path,
    );
    await TafsirTimingDatabaseDataSource(before).insertMissing(
      reciterId: reciter,
      timings: const [
        TafsirTiming(
          fileName: 'Tafsiirka xisbiga-01-aad.mp3',
          surahNumber: 1,
          ayahNumber: 1,
          startMs: 56100,
          endMs: 76500,
        ),
      ],
    );
    await before.close();

    // The update: opening with every migration runs v13 on the existing file.
    final after = await AppDatabase.open(migrations: allMigrations, path: path);
    addTearDown(after.close);
    final upgraded = TafsirTimingDatabaseDataSource(after);

    expect(await upgraded.countForReciter(reciter), 6235);
    expect(
      await upgraded.fileNamesForReciter(reciter),
      isNot(contains('Tafsiirka xisbiga-01-aad.mp3')),
    );
    expect(
      (await upgraded.timingFor(
        reciterId: reciter,
        surahNumber: 1,
        ayahNumber: 1,
      ))!.fileName,
      'Tafsiirka_Xisbiga_1-aad.mp3',
    );
  });

  test('a phone at v13 gets its file names renamed in place by v14', () async {
    final dir = Directory.systemTemp.createTempSync('tafsir_v14');
    addTearDown(() => dir.deleteSync(recursive: true));
    final path = '${dir.path}/quran_user.db';

    // What a phone holds today: the v13 timings, file names with spaces.
    final before = await AppDatabase.open(
      migrations: allMigrations
          .where((m) => m.version < TafsirTimingTable.seedVersion)
          .toList(),
      path: path,
    );
    await before.execute('DELETE FROM ${TafsirTimingTable.name}');
    for (final statement in tafsirTimingSeedStatements) {
      await before.execute(
        statement.replaceAllMapped(
          RegExp(r"'Tafsiirka_Xisbiga_([0-9]+)-aad\.mp3'"),
          (m) => "'Tafsiirka Xisbiga ${m[1]}-aad.mp3'",
        ),
      );
    }
    await before.execute(
      'PRAGMA user_version = ${TafsirTimingTable.seedVersion}',
    );
    final rowsBefore = await before.query(
      TafsirTimingTable.name,
      orderBy: TafsirTimingTable.columnId,
    );
    await before.close();
    expect(rowsBefore, hasLength(6235));
    expect(
      rowsBefore.where(
        (r) => (r[TafsirTimingTable.columnFileName]! as String).contains(' '),
      ),
      hasLength(6235),
    );

    // The update: only v14 runs, on the existing rows.
    final after = await AppDatabase.open(migrations: allMigrations, path: path);
    addTearDown(after.close);
    final rowsAfter = await after.query(
      TafsirTimingTable.name,
      orderBy: TafsirTimingTable.columnId,
    );

    expect(rowsAfter, hasLength(rowsBefore.length));
    for (var i = 0; i < rowsBefore.length; i++) {
      final was = rowsBefore[i];
      final now = rowsAfter[i];
      // Everything but the file name exactly as it was, ids included.
      for (final column in [
        TafsirTimingTable.columnId,
        TafsirTimingTable.columnReciterId,
        TafsirTimingTable.columnSurahNumber,
        TafsirTimingTable.columnAyahNumber,
        TafsirTimingTable.columnStartMs,
        TafsirTimingTable.columnEndMs,
      ]) {
        expect(now[column], was[column], reason: '$column of row $i');
      }
      expect(
        now[TafsirTimingTable.columnFileName],
        (was[TafsirTimingTable.columnFileName]! as String).replaceAll(' ', '_'),
      );
    }
    expect(
      await TafsirTimingDatabaseDataSource(after).fileNamesForReciter(reciter),
      {
        for (var hizb = 1; hizb <= 60; hizb++)
          'Tafsiirka_Xisbiga_$hizb-aad.mp3',
      },
    );
  });
}
