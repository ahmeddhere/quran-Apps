import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:quran_app/core/database/app_database.dart';
import 'package:quran_app/features/audio/data/tafsir_set_sync.dart';
import 'package:quran_app/features/audio/data/tafsir_timing_database_data_source.dart';
import 'package:quran_app/features/audio/data/tafsir_timing_table.dart';
import 'package:quran_app/features/audio/data/timed_tafsir_reciters.dart';
import 'package:quran_app/features/audio/data/timing_files.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

// Made by tool/publish_tafsir_set_timings.py's own code, of
// [["1",1,1,0,1000],["1",1,2,1000,2500],["2",1,3,500,900]].
const _version =
    'db6fc8bbf026f860c41c5d505628e0b795ca2dacb2a80c149902268a26f0839c';
final _body = utf8.encode(
  jsonEncode({
    'kind': 'tafsir',
    'id': 8,
    'file_name': 'tafsir_timings',
    'timings': [
      ['1', 1, 1, 0, 1000],
      ['1', 1, 2, 1000, 2500],
      ['2', 1, 3, 500, 900],
    ],
  }),
);

void main() {
  late Database db;
  late TafsirTimingDatabaseDataSource timings;
  late List<String> requested;
  late String? published;
  late List<int> body;

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  setUp(() async {
    db = await AppDatabase.open(
      migrations: [
        ...TafsirReciterTable.migrations,
        ...TafsirTimingTable.migrations,
      ],
      path: inMemoryDatabasePath,
    );
    timings = TafsirTimingDatabaseDataSource(db);
    requested = [];
    published = _version;
    body = _body;
  });

  tearDown(() => db.close());

  Future<List<int>> sync() => TafsirSetSync(
    server: TimingFiles(
      baseUrl: Uri.parse('https://example.test/timings'),
      client: MockClient((request) async {
        requested.add(request.url.path);
        if (!request.url.path.endsWith('/manifest.json')) {
          return http.Response.bytes(body, 200);
        }
        return http.Response(
          jsonEncode({
            'format': 1,
            'sets': [
              // Sheekh Abdiqani's set, not one of these Sheikhs'.
              {
                'kind': 'tafsir',
                'id': 1,
                'name': 'Abdiqani',
                'files': [
                  {'name': 'A_1.mp3', 'version': 'x'},
                ],
              },
              // Qur'an reciter 8: the same number, another kind.
              {
                'kind': 'quran',
                'id': 8,
                'name': 'old',
                'files': [
                  {'name': 'tafsir_timings', 'version': 'y'},
                ],
              },
              if (published != null)
                {
                  'kind': 'tafsir',
                  'id': 8,
                  'name': 'Sh. Dr. Ali Mohamed Salah',
                  'files': [
                    {'name': 'tafsir_timings', 'version': published},
                  ],
                },
            ],
          }),
          200,
        );
      }),
    ),
    timings: timings,
  ).sync();

  test('the Sheikh is on offer, under his name, once synced', () async {
    expect((await timings.reciters()).map((r) => r.id), [1]);

    expect(await sync(), [8]);

    expect(
      (await timings.reciters()).last,
      TimedTafsirReciters.all.single.reciter,
    );
    expect((await timings.reciters()).last.name, 'Sh. Dr. Ali Mohamed Salah');
    final timing = await timings.timingFor(
      reciterId: 8,
      surahNumber: 1,
      ayahNumber: 3,
    );
    expect(timing!.fileName, '2.opus');
    expect((timing.startMs, timing.endMs), (500, 900));
  });

  test('a set already held is not downloaded again', () async {
    await sync();
    requested.clear();

    expect(await sync(), isEmpty);
    expect(requested, ['/timings/manifest.json']);
  });

  test('a set that does not match its version changes nothing', () async {
    await sync();
    published = 'f' * 64;

    await expectLater(sync(), throwsFormatException);
    expect(await timings.countForReciter(8), 3);
  });

  test('a set the manifest no longer lists is kept', () async {
    await sync();
    published = null;

    expect(await sync(), isEmpty);
    expect(await timings.countForReciter(8), 3);
  });

  test('his timings are fetched from tafsir/8, like his audio', () async {
    await sync();
    expect(requested.last, startsWith('/timings/tafsir/8/'));
  });

  test('his audio is asked for in his own folder', () {
    final sheikh = TimedTafsirReciters.all.single;
    expect(
      sheikh.audioConfig
          .urlFor(TimedTafsirReciter.fileNameFor('12'))
          .toString(),
      'https://212.47.78.160/Tafsiir/8/12.opus',
    );
    expect(
      File('tool/publish_tafsir_set_timings.py').readAsStringSync(),
      contains('RECITER_ID = ${sheikh.reciter.id} '),
    );
  });
}
