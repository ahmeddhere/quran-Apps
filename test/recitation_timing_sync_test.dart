import 'dart:convert';
import 'dart:io' show HttpDate;

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:quran_app/core/database/app_database.dart';
import 'package:quran_app/features/audio/data/recitation_timing_database_data_source.dart';
import 'package:quran_app/features/audio/data/recitation_timing_sync.dart';
import 'package:quran_app/features/audio/data/recitation_timing_table.dart';
import 'package:quran_app/features/audio/data/recitation_timings.dart';
import 'package:quran_app/features/audio/data/signed_timing_client.dart';
import 'package:quran_app/features/audio/data/tafsir_timing_cipher.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

// From the quran-image server's own code (quran_image/tafsir_timings.py), app
// key bytes 32..63: [_sealed] is `seal(*response_keys(APP, _nonce), gzip(...))`
// of {"reciter_id":101,"file_name":"ayah_timings","timings":[[1,1,0,6000],
// [1,2,6000,11000]]}, [_version] its `file_version("ayah_timings", ...)`.
final _appKey = [for (var i = 32; i < 64; i++) i];
const _nonce = '0000000000000000000000000000000a';
const _version =
    'fa468615b24903c51199443c6fa82494e889605085d757d1e98f1d398b703dce';
const _sealed =
    'UVRUMU/WwvQw3Kd3i1Plk4iFljybF/0JVb60hfKRURvdON0SLUiQiD3mdzuRigLTS7BqftNt'
    '55xqnjczfa/12/re4xmfKN5yakHq7y5sKr1YFiiiexV7oY2KXXnUT89RHeOpHqjySVD0VlIk'
    '5Zb5fqObLrAxZ6BAH8TebGzS+jHkG5jNgYvRFGcjBYfmpYhmet0=';

void main() {
  test('timings are asked of the server root, never under /data', () {
    // A build without config/dev.json has `/data` on the page renderer's URL;
    // `/data/v1/recitation-timings/...` is a 404 there.
    expect(SignedTimingClient.defaultBaseUrl.path, '/');
  });

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  final cipher = TafsirTimingCipher(_appKey);
  final serverNow = DateTime.utc(2027, 1, 15, 8);

  late Database db;
  late RecitationTimingDatabaseDataSource timings;
  late SharedPreferences prefs;
  late List<String> requested;

  /// What the manifest lists: reciter id -> version.
  late Map<int, String> published;

  /// How many more requests fail the way a keep-alive connection the server
  /// has already closed does.
  late int dropped;

  http.Client server() => MockClient((request) async {
    // /v1/recitation-timings/<endpoint>
    expect(request.url.pathSegments.take(2), ['v1', 'recitation-timings']);
    final endpoint = request.url.pathSegments.skip(2).join('/');
    requested.add(endpoint);
    if (endpoint != 'manifest' && dropped > 0) {
      dropped--;
      throw http.ClientException(
        'Connection closed before full header was received',
        request.url,
      );
    }
    final h = request.headers;
    final valid =
        h['X-TT-Sig'] ==
        cipher.sign(
          endpoint: endpoint,
          device: h['X-TT-Device']!,
          time: h['X-TT-Time']!,
          nonce: h['X-TT-Nonce']!,
        );
    final date = {'date': HttpDate.format(serverNow)};
    if (!valid) return http.Response('', 404, headers: date);
    if (endpoint == 'manifest') {
      return http.Response(
        jsonEncode({
          'format': 3,
          'reciters': [
            for (final MapEntry(:key, :value) in published.entries)
              {
                'id': key,
                'name': 'Reciter $key',
                'files': [
                  {'name': 'ayah_timings', 'version': value, 'records': 2},
                ],
              },
          ],
        }),
        200,
        headers: date,
      );
    }
    return http.Response.bytes(base64.decode(_sealed), 200, headers: date);
  });

  RecitationTimingSync sync() => RecitationTimingSync(
    server: SignedTimingClient(
      namespace: 'recitation-timings',
      cipher: cipher,
      prefs: prefs,
      baseUrl: Uri.parse('https://example.test'),
      client: server(),
      now: () => serverNow,
      nonce: () => _nonce,
    ),
    timings: timings,
  );

  setUp(() async {
    db = await AppDatabase.open(
      migrations: RecitationTimingTable.migrations,
      path: inMemoryDatabasePath,
    );
    timings = RecitationTimingDatabaseDataSource(db);
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
    requested = [];
    published = {101: _version};
    dropped = 0;
  });

  tearDown(() => db.close());

  test('downloads a published reciter and makes it playable', () async {
    expect(await sync().sync(), [101]);
    expect(requested, ['manifest', 'reciters/101/files/$_version']);

    final loaded = RecitationTimings(timings);
    await loaded.reload();
    expect(loaded.hasTimings(101), isTrue);
    expect(loaded.spanOf(101, 1, 2), (
      start: const Duration(seconds: 6),
      end: const Duration(seconds: 11),
    ));
  });

  test('retries a request whose connection the server had closed', () async {
    dropped = 1;
    expect(await sync().sync(), [101]);
    expect(requested, [
      'manifest',
      'reciters/101/files/$_version',
      'reciters/101/files/$_version',
    ]);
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
    expect(requested, ['manifest']);
  });

  test('a reciter the manifest drops is hidden again', () async {
    await sync().sync();
    published = {};
    expect(await sync().sync(), [101]);
    expect(await timings.readAll(), isEmpty);
  });

  test('ignores ids the app has no gapless reciter for', () async {
    published = {7: _version};
    expect(await sync().sync(), isEmpty);
    expect(requested, ['manifest']);
  });
}
