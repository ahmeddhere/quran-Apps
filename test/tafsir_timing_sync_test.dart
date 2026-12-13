import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:quran_app/core/database/app_database.dart';
import 'package:quran_app/features/audio/data/tafsir_timing_database_data_source.dart';
import 'package:quran_app/features/audio/data/tafsir_timing_sync.dart';
import 'package:quran_app/features/audio/data/tafsir_timing_table.dart';
import 'package:quran_app/features/audio/data/timing_files.dart';
import 'package:quran_app/features/audio/domain/tafsir_timing.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

// [_version] is the publisher's `file_version("A_1.mp3", ...)` of
// [[1,1,0,1000],[1,2,1000,2500]] — the server's own vector, so these tests
// prove the app computes versions exactly as the publisher does.
const _version =
    '20fc07c629b6756f06b90e9208ebe244df738026edb24c62b018f0578e426777';
const _file = 'tafsir/1/$_version.json';

List<int> _encoded(List<List<int>> rows) => utf8.encode(
  jsonEncode({
    'kind': 'tafsir',
    'id': 1,
    'file_name': 'A_1.mp3',
    'timings': rows,
  }),
);

void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  late Database db;
  late TafsirTimingDatabaseDataSource timings;
  late List<String> requested;
  late List<int> body;
  late bool missing;
  late bool listed;

  /// What the manifest lists for tafsir/1: file name -> version.
  late Map<String, String> published;

  /// The plain files under `https://example.test/timings/`.
  http.Client server() => MockClient((request) async {
    final path = request.url.pathSegments.skip(1).join('/');
    requested.add(path);
    if (path == 'manifest.json') {
      return http.Response(
        jsonEncode({
          'format': 1,
          'sets': [
            if (listed)
              {
                'kind': 'tafsir',
                'id': 1,
                'name': 'Sheekh Test',
                'files': [
                  for (final MapEntry(:key, :value) in published.entries)
                    {'name': key, 'version': value, 'records': 2},
                ],
              },
          ],
        }),
        200,
      );
    }
    if (missing) return http.Response('', 404);
    return http.Response.bytes(body, 200);
  });

  TafsirTimingSync sync() => TafsirTimingSync(
    server: TimingFiles(
      baseUrl: Uri.parse('https://example.test/timings'),
      client: server(),
    ),
    timings: timings,
  );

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
    missing = false;
    listed = true;
    body = _encoded([
      [1, 1, 0, 1000],
      [1, 2, 1000, 2500],
    ]);
    // what the bundled seed holds, plus one file the server added
    published = {
      ...await timings.fileVersionsForReciter(1),
      'A_1.mp3': _version,
    };
  });

  tearDown(() => db.close());

  test('computes a file version exactly as the server does', () {
    expect(
      TafsirTimingDatabaseDataSource.fileVersion('A_1.mp3', const [
        // out of order on purpose: the version does not depend on it
        TafsirTiming(
          fileName: 'A_1.mp3',
          surahNumber: 1,
          ayahNumber: 2,
          startMs: 1000,
          endMs: 2500,
        ),
        TafsirTiming(
          fileName: 'A_1.mp3',
          surahNumber: 1,
          ayahNumber: 1,
          startMs: 0,
          endMs: 1000,
        ),
      ]),
      _version,
    );
  });

  test('a seed that matches what is published downloads nothing', () async {
    published.remove('A_1.mp3');

    expect(await sync().sync(), isEmpty);
    expect(requested, ['manifest.json']);
  });

  test('downloads only the file that differs', () async {
    final seeded = await timings.countForReciter(1);
    expect(seeded, greaterThan(1000));

    expect(await sync().sync(), [1]);

    expect(requested, ['manifest.json', _file]);
    expect(await timings.countForReciter(1), seeded + 2);
    final second = await timings.findTiming(
      reciterId: 1,
      fileName: 'A_1.mp3',
      surahNumber: 1,
      ayahNumber: 2,
    );
    expect(second?.endMs, 2500);
    // Id 1's name is the app's own: the server's name never replaces it.
    expect(
      (await timings.reciters()).single.name,
      TafsirReciterTable.abdiqaniCayniName,
    );
  });

  test('does not download an unchanged file again', () async {
    await sync().sync();
    requested.clear();

    expect(await sync().sync(), isEmpty);
    expect(requested, ['manifest.json']);
  });

  test('a corrected file replaces only that file', () async {
    await timings.applyFiles(
      reciterId: 1,
      name: 'Sheekh Test',
      replace: {
        'A_1.mp3': const [
          TafsirTiming(
            fileName: 'A_1.mp3',
            surahNumber: 1,
            ayahNumber: 1,
            startMs: 0,
            endMs: 999,
          ),
        ],
      },
    );
    final before = await timings.fileVersionsForReciter(1);

    expect(await sync().sync(), [1]);

    expect(requested, ['manifest.json', _file]);
    final after = await timings.fileVersionsForReciter(1);
    expect(after['A_1.mp3'], _version);
    expect({...after}..remove('A_1.mp3'), {...before}..remove('A_1.mp3'));
  });

  test('a file the server no longer lists is dropped', () async {
    published = {'A_1.mp3': _version};

    expect(await sync().sync(), [1]);

    expect(await timings.countForReciter(1), 2);
    expect(await timings.fileNamesForReciter(1), {'A_1.mp3'});
  });

  test('rejects a changed body and keeps the current timings', () async {
    final before = await timings.countForReciter(1);
    body = _encoded([
      [1, 1, 0, 1000],
      [1, 2, 1000, 2501],
    ]);

    await expectLater(sync().sync(), throwsA(isA<FormatException>()));
    expect(await timings.countForReciter(1), before);
  });

  test('a missing file (404) changes nothing', () async {
    final before = await timings.countForReciter(1);
    missing = true;

    await expectLater(sync().sync(), throwsA(isA<http.ClientException>()));
    expect(await timings.countForReciter(1), before);
  });

  test('a manifest without his set changes nothing', () async {
    final before = await timings.countForReciter(1);
    listed = false;

    expect(await sync().sync(), isEmpty);
    expect(await timings.countForReciter(1), before);
  });

  test('his set is tafsir/1, his catalog id', () {
    expect(TafsirTimingSync.setId, 1);
  });

  test('rejects a file that is not the version it asked for', () async {
    final before = await timings.fileVersionsForReciter(1);
    published['A_1.mp3'] = 'ab' * 32;

    await expectLater(sync().sync(), throwsA(isA<FormatException>()));
    expect(await timings.fileVersionsForReciter(1), before);
  });

  test('a manifest that lists no files changes nothing', () async {
    final before = await timings.countForReciter(1);
    published = {};

    await expectLater(sync().sync(), throwsA(isA<FormatException>()));
    expect(await timings.countForReciter(1), before);
  });
}
