import 'dart:convert';
import 'dart:io' show gzip;

import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../domain/tafsir_timing.dart';
import 'signed_timing_client.dart';
import 'tafsir_timing_cipher.dart';
import 'tafsir_timing_database_data_source.dart';

/// Brings `tafsir_timings` up to date with the timing sets published on the
/// server, so a corrected or new timing JSON reaches phones without a new
/// build — see `tool/publish_tafsir_timings.py`.
///
/// The server is the quran-image service (HTTPS), whose
/// `quran_image/tafsir_timings.py` keeps the sets sealed under a master key the
/// app never sees. It answers only signed requests (see [SignedTimingClient]),
/// and a set comes back re-sealed for the nonce of the request that asked for
/// it.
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
  final SignedTimingClient _server;
  final TafsirTimingDatabaseDataSource _timings;

  TafsirTimingSync({
    required TafsirTimingCipher cipher,
    required TafsirTimingDatabaseDataSource timings,
    required SharedPreferences prefs,
    Uri? baseUrl,
    http.Client? client,
    DateTime Function()? now,
    @visibleForTesting String Function()? nonce,
  }) : _timings = timings,
       _server = SignedTimingClient(
         namespace: 'tafsir-timings',
         cipher: cipher,
         prefs: prefs,
         baseUrl: baseUrl,
         client: client,
         now: now,
         nonce: nonce,
       );

  /// Checks the server once and applies every changed timing set. Returns the
  /// ids of the reciters whose timings were replaced; throws on any failure,
  /// having applied whatever reciters came before it.
  Future<List<int>> sync() async {
    final manifest = jsonDecode(
      utf8.decode((await _server.get('manifest')).body),
    );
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
    final response = await _server.get('reciters/$reciterId/files/$version');
    final payload =
        jsonDecode(
              utf8.decode(
                gzip.decode(
                  _server.cipher.openResponse(response.body, response.nonce),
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
}
