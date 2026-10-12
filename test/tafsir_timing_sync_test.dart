import 'dart:convert';
import 'dart:io' show HttpDate;

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:quran_app/core/database/app_database.dart';
import 'package:quran_app/features/audio/data/tafsir_timing_cipher.dart';
import 'package:quran_app/features/audio/data/tafsir_timing_database_data_source.dart';
import 'package:quran_app/features/audio/data/tafsir_timing_sync.dart';
import 'package:quran_app/features/audio/data/tafsir_timing_table.dart';
import 'package:quran_app/features/audio/domain/tafsir_timing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

// Vectors from the quran-image server's own code (quran_image/tafsir_timings.py)
// with app key bytes 32..63: [_sealed] is its `seal(*response_keys(APP, _nonce),
// gzip(...))` of one audio file's timings — {"reciter_id":1,"file_name":
// "A_1.mp3","timings":[[1,1,0,1000],[1,2,1000,2500]]} — [_version] its
// `file_version("A_1.mp3", ...)` of them, and [_signature] its
// `signature(APP, "reciters/1/files/<_version>", "device-0001", "1800000000",
// _nonce)` — so these tests prove the app speaks exactly the server's protocol.
final _appKey = [for (var i = 32; i < 64; i++) i];
const _nonce = '0000000000000000000000000000000a';
const _version =
    '20fc07c629b6756f06b90e9208ebe244df738026edb24c62b018f0578e426777';
const _sealed =
    'UVRUMV8gZIW9+fJnMFFQpG3WbfOH7qC7dvRF/3z2zurpZjk3rE2qXFozlT6qTZ5ktXEMZH2n'
    '/63mhtd0NS1iBfu/kVkl+BFT3X7uKai6o0kI2mxUXq0Z4zWThGQMXPfm8U3ORVinCPI2F+jH'
    'ycihWLfEIigkBtAqK+tQPyHUImbm87W0UHMJCeppzlY4d1n9SQ==';
const _signature =
    '6dd8c41d87f77591bb0883fad451bd9046eef8dacb029a90ce83ab73a64c2968';
const _file = 'reciters/1/files/$_version';

void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  final cipher = TafsirTimingCipher(_appKey);
  final serverNow = DateTime.utc(2027, 1, 15, 8);

  late Database db;
  late TafsirTimingDatabaseDataSource timings;
  late SharedPreferences prefs;
  late List<String> requested;
  late List<int> body;

  /// What the manifest lists for reciter 1: file name -> version.
  late Map<String, String> published;

  /// Checks every request the way the server does — signature over endpoint,
  /// device, time and nonce, time within five minutes — and answers 404 to
  /// anything that fails, carrying a `Date` header like the real one.
  http.Client server() => MockClient((request) async {
    final endpoint = request.url.pathSegments.skip(2).join('/');
    requested.add(endpoint);
    final h = request.headers;
    final time = int.parse(h['X-TT-Time']!);
    final valid =
        h['X-TT-Sig'] ==
            cipher.sign(
              endpoint: endpoint,
              device: h['X-TT-Device']!,
              time: h['X-TT-Time']!,
              nonce: h['X-TT-Nonce']!,
            ) &&
        (time - serverNow.millisecondsSinceEpoch ~/ 1000).abs() <= 300;
    final date = {'date': HttpDate.format(serverNow)};
    if (!valid) return http.Response('', 404, headers: date);
    if (endpoint == 'manifest') {
      return http.Response(
        jsonEncode({
          'format': 3,
          'reciters': [
            {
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
        headers: date,
      );
    }
    return http.Response.bytes(body, 200, headers: date);
  });

  TafsirTimingSync sync({DateTime? deviceNow}) => TafsirTimingSync(
    cipher: cipher,
    timings: timings,
    prefs: prefs,
    baseUrl: Uri.parse('https://example.test'),
    client: server(),
    now: () => deviceNow ?? serverNow,
    nonce: () => _nonce,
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
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
    requested = [];
    body = base64.decode(_sealed);
    // what the bundled seed holds, plus one file the server added
    published = {
      ...await timings.fileVersionsForReciter(1),
      'A_1.mp3': _version,
    };
  });

  tearDown(() => db.close());

  test('signs exactly as the server checks', () {
    expect(
      cipher.sign(
        endpoint: _file,
        device: 'device-0001',
        time: '1800000000',
        nonce: _nonce,
      ),
      _signature,
    );
  });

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
    expect(requested, ['manifest']);
  });

  test('downloads only the file that differs', () async {
    final seeded = await timings.countForReciter(1);
    expect(seeded, greaterThan(1000));

    expect(await sync().sync(), [1]);

    expect(requested, ['manifest', _file]);
    expect(await timings.countForReciter(1), seeded + 2);
    final second = await timings.findTiming(
      reciterId: 1,
      fileName: 'A_1.mp3',
      surahNumber: 1,
      ayahNumber: 2,
    );
    expect(second?.endMs, 2500);
    expect((await timings.reciters()).single.name, 'Sheekh Test');
  });

  test('does not download an unchanged file again', () async {
    await sync().sync();
    requested.clear();

    expect(await sync().sync(), isEmpty);
    expect(requested, ['manifest']);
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

    expect(requested, ['manifest', _file]);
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

  test('a phone whose clock is wrong corrects it and retries', () async {
    final slow = serverNow.subtract(const Duration(hours: 3));

    expect(await sync(deviceNow: slow).sync(), [1]);
    expect(requested, ['manifest', 'manifest', _file]);
  });

  test('rejects a tampered body and keeps the current timings', () async {
    final before = await timings.countForReciter(1);
    body = base64.decode(_sealed)..[30] ^= 1;

    await expectLater(
      sync().sync(),
      throwsA(isA<TafsirTimingCipherException>()),
    );
    expect(await timings.countForReciter(1), before);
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

  test('a body sealed for another request does not open', () {
    expect(
      () => cipher.openResponse(
        base64.decode(_sealed),
        '0000000000000000000000000000000b',
      ),
      throwsA(isA<TafsirTimingCipherException>()),
    );
  });
}
