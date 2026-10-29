import 'dart:convert';
import 'dart:io' show gzip;

import 'gapless_reciters.dart';
import 'recitation_timing_database_data_source.dart';
import 'signed_timing_client.dart';

/// Brings `recitation_timings` up to date with the gapless reciters' timings
/// published on the server — `/v1/recitation-timings/...`, the same signed
/// service as the tafsir timings (see `TafsirTimingSync`), published with
/// `tool/publish_tafsir_timings.py build --kind recitation`.
///
/// The manifest has the tafsir manifest's shape, but each reciter lists
/// exactly one file — [RecitationTimingDatabaseDataSource.fileName], every
/// ayah of the reciter in one set. Per-surah files would cost a phone 114
/// requests per reciter on its first sync, past the server's daily per-device
/// budget; one set is ~50 KB compressed.
///
/// Only reciters in [GaplessReciters] are taken: an id the app has no audio
/// URL for is no use to it. A catalog reciter the manifest no longer lists has
/// its timings dropped, which hides it again. Nothing is fatal: a failure
/// leaves the timings as they were.
class RecitationTimingSync {
  final SignedTimingClient _server;
  final RecitationTimingDatabaseDataSource _timings;

  RecitationTimingSync({
    required SignedTimingClient server,
    required RecitationTimingDatabaseDataSource timings,
  }) : _server = server,
       _timings = timings;

  /// Checks the server once and applies every changed reciter. Returns the ids
  /// whose timings changed; throws on any failure, having applied whatever
  /// reciters came before it.
  Future<List<int>> sync() async {
    final manifest = jsonDecode(
      utf8.decode((await _server.get('manifest')).body),
    );
    if (manifest is! Map || manifest['format'] != 3) {
      throw const FormatException('unsupported recitation timing manifest');
    }
    final known = {for (final r in GaplessReciters.all) r.id};
    final published = <int, String>{};
    for (final reciter in manifest['reciters'] as List) {
      final id = reciter['id'] as int;
      if (!known.contains(id)) continue;
      final files = reciter['files'] as List;
      if (files.length != 1 ||
          files.single['name'] != RecitationTimingDatabaseDataSource.fileName) {
        throw FormatException(
          'recitation reciter $id must list one timing set',
        );
      }
      published[id] = files.single['version'] as String;
    }

    final held = await _timings.readAll();
    final updated = <int>[];
    for (final id in known) {
      final version = published[id];
      final rows = held[id];
      if (version == null) {
        if (rows == null) continue;
        await _timings.replaceReciter(id, const []);
      } else {
        if (rows != null &&
            RecitationTimingDatabaseDataSource.fileVersion(rows) == version) {
          continue;
        }
        await _timings.replaceReciter(id, await _download(id, version));
      }
      updated.add(id);
    }
    return updated;
  }

  /// [reciterId]'s timings, checked to be exactly the [version] asked for.
  Future<List<RecitationTiming>> _download(
    int reciterId,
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
        payload['file_name'] != RecitationTimingDatabaseDataSource.fileName) {
      throw FormatException('timing set is not reciter $reciterId\'s');
    }
    final timings = <RecitationTiming>[
      for (final row in payload['timings']! as List)
        (
          surah: row[0] as int,
          ayah: row[1] as int,
          startMs: row[2] as int,
          endMs: row[3] as int,
        ),
    ];
    if (timings.isEmpty ||
        RecitationTimingDatabaseDataSource.fileVersion(timings) != version) {
      throw FormatException('reciter $reciterId timings are not $version');
    }
    return timings;
  }
}
