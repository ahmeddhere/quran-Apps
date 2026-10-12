import 'dart:async';
import 'dart:convert';
import 'dart:io' show HttpDate, gzip;
import 'dart:math';
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../../quran/data/quran_image_config.dart';
import '../domain/tafsir_timing.dart';
import 'tafsir_timing_cipher.dart';
import 'tafsir_timing_database_data_source.dart';

/// Brings `tafsir_timings` up to date with the timing sets published on the
/// server, so a corrected or new timing JSON reaches phones without a new
/// build — see `tool/publish_tafsir_timings.py`.
///
/// The server is the quran-image service (HTTPS), whose
/// `quran_image/tafsir_timings.py` keeps the sets sealed under a master key the
/// app never sees. It answers only signed requests: each carries this
/// install's device id, the time, a fresh nonce and an HMAC over them (see
/// [TafsirTimingCipher.sign]), and anything else gets a plain 404. A set comes
/// back re-sealed for the nonce of the request that asked for it.
///
/// Timings are published per audio file. The manifest lists each file's
/// version — a hash of its timings, see
/// [TafsirTimingDatabaseDataSource.fileVersion] — and this phone computes the
/// same from the rows it holds, so only files that differ are downloaded:
/// correcting one file costs one small request, and an install whose bundled
/// seed already matches downloads nothing. A file the manifest no longer
/// lists is dropped. Nothing is fatal: no connection, a 404 or 429, a bad
/// body — each leaves the timings exactly as they were (the bundled seed, or
/// the last good sync).
class TafsirTimingSync {
  static const Duration _timeout = Duration(seconds: 30);

  /// Past this the server rejects the request's time, so the device clock is
  /// corrected from the response's `Date` header and the request retried.
  static const Duration _maxSkew = Duration(minutes: 4);

  static const String _deviceKey = 'tafsir_timing_device_id';

  final Uri _baseUrl;
  final http.Client _client;
  final TafsirTimingCipher _cipher;
  final TafsirTimingDatabaseDataSource _timings;
  final SharedPreferences _prefs;
  final DateTime Function() _now;
  final String Function()? _nonce;
  final Random _random = Random.secure();

  /// Server time minus device time, learned from a rejected request.
  Duration _clockOffset = Duration.zero;

  TafsirTimingSync({
    required TafsirTimingCipher cipher,
    required TafsirTimingDatabaseDataSource timings,
    required SharedPreferences prefs,
    Uri? baseUrl,
    http.Client? client,
    DateTime Function()? now,
    @visibleForTesting String Function()? nonce,
  }) : _cipher = cipher,
       _timings = timings,
       _prefs = prefs,
       _baseUrl = baseUrl ?? QuranImageConfig.dev.baseUrl,
       _client = client ?? http.Client(),
       _now = now ?? DateTime.now,
       _nonce = nonce;

  /// Checks the server once and applies every changed timing set. Returns the
  /// ids of the reciters whose timings were replaced; throws on any failure,
  /// having applied whatever reciters came before it.
  Future<List<int>> sync() async {
    final manifest = jsonDecode(utf8.decode((await _get('manifest')).body));
    if (manifest is! Map || manifest['format'] != 3) {
      throw const FormatException('unsupported timing manifest');
    }
    final updated = <int>[];
    for (final reciter in manifest['reciters'] as List) {
      final id = reciter['id'] as int;
      final published = {
        for (final file in reciter['files'] as List)
          file['name'] as String: file['version'] as String,
      };
      // An empty list would silently take the reciter's tafsir away; a bad
      // publish should be fixed on the server, not obeyed.
      if (published.isEmpty) {
        throw FormatException('timing manifest lists no files for reciter $id');
      }

      final held = await _timings.fileVersionsForReciter(id);
      final changed = {
        for (final MapEntry(key: name, value: version) in published.entries)
          if (held[name] != version) name: version,
      };
      final removed = held.keys.toSet().difference(published.keys.toSet());
      if (changed.isEmpty && removed.isEmpty) continue;

      // Everything is downloaded and checked before anything is written, so
      // a failure part-way keeps this reciter exactly as it was.
      final replace = <String, List<TafsirTiming>>{};
      for (final MapEntry(key: name, value: version) in changed.entries) {
        replace[name] = await _downloadFile(id, name, version);
      }
      await _timings.applyFiles(
        reciterId: id,
        name: reciter['name'] as String,
        replace: replace,
        remove: removed,
      );
      updated.add(id);
    }
    return updated;
  }

  /// One audio file's timings, checked to be exactly the [version] asked for.
  Future<List<TafsirTiming>> _downloadFile(
    int reciterId,
    String fileName,
    String version,
  ) async {
    final response = await _get('reciters/$reciterId/files/$version');
    final payload =
        jsonDecode(
              utf8.decode(
                gzip.decode(
                  _cipher.openResponse(response.body, response.nonce),
                ),
              ),
            )
            as Map<String, Object?>;
    if (payload['reciter_id'] != reciterId ||
        payload['file_name'] != fileName) {
      throw FormatException('timing file is not $reciterId/$fileName');
    }
    final timings = [
      for (final row in payload['timings']! as List)
        TafsirTiming(
          fileName: fileName,
          surahNumber: row[0] as int,
          ayahNumber: row[1] as int,
          startMs: row[2] as int,
          endMs: row[3] as int,
        ),
    ];
    if (timings.isEmpty ||
        TafsirTimingDatabaseDataSource.fileVersion(fileName, timings) !=
            version) {
      throw FormatException('timing file $fileName is not version $version');
    }
    return timings;
  }

  /// A random id for this install, made once — what the server counts this
  /// device's daily requests against. It identifies nothing about the user.
  String get _deviceId {
    final stored = _prefs.getString(_deviceKey);
    if (stored != null) return stored;
    final id = _hex(16);
    unawaited(_prefs.setString(_deviceKey, id));
    return id;
  }

  String _hex(int bytes) => [
    for (var i = 0; i < bytes; i++)
      _random.nextInt(256).toRadixString(16).padLeft(2, '0'),
  ].join();

  Future<({Uint8List body, String nonce})> _get(
    String endpoint, {
    bool retried = false,
  }) async {
    final device = _deviceId;
    final nonce = _nonce?.call() ?? _hex(16);
    final time = '${_now().add(_clockOffset).millisecondsSinceEpoch ~/ 1000}';
    final url = _baseUrl.replace(
      pathSegments: [
        ..._baseUrl.pathSegments.where((s) => s.isNotEmpty),
        'v1',
        'tafsir-timings',
        ...endpoint.split('/'),
      ],
    );
    final response = await _client
        .get(
          url,
          headers: {
            'X-TT-Device': device,
            'X-TT-Time': time,
            'X-TT-Nonce': nonce,
            'X-TT-Sig': _cipher.sign(
              endpoint: endpoint,
              device: device,
              time: time,
              nonce: nonce,
            ),
          },
        )
        .timeout(_timeout);

    if (response.statusCode == 404 && !retried && _correctClock(response)) {
      return _get(endpoint, retried: true);
    }
    if (response.statusCode != 200) {
      throw http.ClientException('status ${response.statusCode}', url);
    }
    return (body: response.bodyBytes, nonce: nonce);
  }

  /// Whether [response]'s `Date` shows this device's clock is far enough off
  /// that the server would have rejected the request's time — and if so,
  /// remembers the difference for the retry.
  bool _correctClock(http.Response response) {
    final date = response.headers['date'];
    if (date == null) return false;
    final DateTime server;
    try {
      server = HttpDate.parse(date);
    } on FormatException {
      return false;
    }
    final offset = server.difference(_now());
    if (offset.abs() < _maxSkew) return false;
    _clockOffset = offset;
    return true;
  }
}
