import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:quran_app/core/database/app_database.dart';
import 'package:quran_app/features/audio/data/recitation_timing_database_data_source.dart';
import 'package:quran_app/features/audio/data/recitation_timing_sync.dart';
import 'package:quran_app/features/audio/data/recitation_timing_table.dart';
import 'package:quran_app/features/audio/data/recitation_timings.dart';
import 'package:quran_app/features/audio/data/timing_files.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

// [_version] is the publisher's `file_version("ayah_timings", ...)` of
// [[1,1,0,6000],[1,2,6000,11000]].
const _version =
    'fa468615b24903c51199443c6fa82494e889605085d757d1e98f1d398b703dce';

/// Juhany: 101 on the phone, catalog 51, so quran/51 on the server.
const _juhany = 101;
const _juhanySet = 51;
const _file = 'quran/$_juhanySet/$_version.json';

void main() {
  test('timings are asked of /data/timings on the page server', () {
    expect(TimingFiles.defaultBaseUrl.path, '/data/timings');
    expect(TimingFiles.defaultBaseUrl.scheme, 'https');
  });

  test('a gapless reciter is published under his catalog id', () {
    expect(RecitationTimingSync.setIdOf(101), 51);
    expect(RecitationTimingSync.setIdOf(103), 53);
    expect(RecitationTimingSync.setIdOf(41), 41);
    expect(RecitationTimingSync.setIdOf(50), 50);
  });

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  late Database db;
  late RecitationTimingDatabaseDataSource timings;
  late List<String> requested;

  /// What the manifest lists: set id -> version.
  late Map<int, String> published;

  /// How many more requests fail the way a keep-alive connection the server
  /// has already closed does.
  late int dropped;

  http.Client server() => MockClient((request) async {
    // /timings/<path>
    final path = request.url.pathSegments.skip(1).join('/');
    requested.add(path);
    if (path != 'manifest.json' && dropped > 0) {
      dropped--;
      throw http.ClientException(
        'Connection closed before full header was received',
        request.url,
      );
    }
    if (path == 'manifest.json') {
      return http.Response(
        jsonEncode({
          'format': 1,
          'sets': [
            for (final MapEntry(:key, :value) in published.entries)
              {
                'kind': 'quran',
                'id': key,
                'name': 'Reciter $key',
                'files': [
                  {'name': 'ayah_timings', 'version': value, 'records': 2},
                ],
              },
          ],
        }),
        200,
      );
    }
    if (path != _file) return http.Response('', 404);
    return http.Response.bytes(
      utf8.encode(
        jsonEncode({
          'kind': 'quran',
          'id': _juhanySet,
          'file_name': 'ayah_timings',
          'timings': [
            [1, 1, 0, 6000],
            [1, 2, 6000, 11000],
          ],
        }),
      ),
      200,
    );
  });

  RecitationTimingSync sync() => RecitationTimingSync(
    server: TimingFiles(
      baseUrl: Uri.parse('https://example.test/timings'),
      client: server(),
    ),
    timings: timings,
  );

  setUp(() async {
    db = await AppDatabase.open(
      migrations: RecitationTimingTable.migrations,
      path: inMemoryDatabasePath,
    );
    timings = RecitationTimingDatabaseDataSource(db);
    requested = [];
    published = {_juhanySet: _version};
    dropped = 0;
  });

  tearDown(() => db.close());

  test('downloads a published reciter and makes it playable', () async {
    expect(await sync().sync(), [_juhany]);
    expect(requested, ['manifest.json', _file]);

    final loaded = RecitationTimings(timings);
    await loaded.reload();
    expect(loaded.hasTimings(_juhany), isTrue);
    expect(loaded.spanOf(_juhany, 1, 2), (
      start: const Duration(seconds: 6),
      end: const Duration(seconds: 11),
    ));
  });

  test('retries a request whose connection the server had closed', () async {
    dropped = 1;
    expect(await sync().sync(), [_juhany]);
    expect(requested, ['manifest.json', _file, _file]);
  });

  test('gives up after a second dropped connection', () async {
    dropped = 2;
    await expectLater(sync().sync(), throwsA(isA<http.ClientException>()));
    expect(await timings.readAll(), isEmpty);
  });

  test('downloads nothing when the held version is current', () async {
    await sync().sync();
    requested.clear();
    expect(await sync().sync(), isEmpty);
    expect(requested, ['manifest.json']);
  });

  test('a reciter the manifest drops is hidden again', () async {
    await sync().sync();
    published = {};
    expect(await sync().sync(), [_juhany]);
    expect(await timings.readAll(), isEmpty);
  });

  test('his old ids, 101 and 151, are not Juhany', () async {
    published = {101: _version, 151: _version};
    expect(await sync().sync(), isEmpty);
    expect(requested, ['manifest.json']);
  });

  test('rejects a file that is not the version listed', () async {
    published = {_juhanySet: 'ab' * 32};
    await expectLater(sync().sync(), throwsA(isA<http.ClientException>()));
    expect(await timings.readAll(), isEmpty);
  });
}
