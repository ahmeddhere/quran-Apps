import 'dart:convert';

import 'package:crypto/crypto.dart';

import '../domain/tafsir_timing.dart';
import 'tafsir_timing_database_data_source.dart';
import 'timed_tafsir_reciters.dart';
import 'timing_files.dart';

/// Keeps the timings of [TimedTafsirReciters] up to date with the sets
/// published on the server (see [TimingFiles]) by
/// `tool/publish_tafsir_set_timings.py`.
///
/// A sheikh is `tafsir/<his id>` (Sheikh 8 is `tafsir/8`, like his audio
/// folder `/Tafsiir/8/`), and one set holds every lesson, so a first sync is one download. They land
/// in the same table as Sheekh Abdiqani's, where playback reads them. A
/// sheikh is on offer once his timings are here. Any failure leaves what the
/// phone holds as it was.
class TafsirSetSync {
  final TimingFiles _server;
  final TafsirTimingDatabaseDataSource _timings;
  final List<TimedTafsirReciter> _reciters;

  static const String fileName = 'tafsir_timings';

  TafsirSetSync({
    required TimingFiles server,
    required TafsirTimingDatabaseDataSource timings,
    List<TimedTafsirReciter>? reciters,
  }) : _server = server,
       _timings = timings,
       _reciters = reciters ?? TimedTafsirReciters.all;

  /// Returns the ids of the sheikhs whose timings changed.
  Future<List<int>> sync() async {
    final updated = <int>[];
    for (final sheikh in _reciters) {
      final id = sheikh.reciter.id;
      final set = await _server.set(TimingKind.tafsir, id);
      // Not listed: more likely a bad publish than a tafsir taken back.
      if (set == null) continue;
      final version = set.files[fileName];
      if (set.files.length != 1 || version == null) {
        throw FormatException('tafsir/$id must list one file, $fileName');
      }
      final held = await _timings.timingsForReciter(id);
      if (held.isNotEmpty && versionOf(held) == version) continue;

      final timings = await _download(set, version);
      final byFile = <String, List<TafsirTiming>>{};
      for (final timing in timings) {
        (byFile[timing.fileName] ??= []).add(timing);
      }
      await _timings.applyFiles(
        reciterId: id,
        name: sheikh.reciter.name,
        replace: byFile,
        remove: {
          for (final t in held) t.fileName,
        }.difference(byFile.keys.toSet()),
      );
      updated.add(id);
    }
    return updated;
  }

  Future<List<TafsirTiming>> _download(
    PublishedTimingSet set,
    String version,
  ) async {
    final payload = await _server.file(set, fileName);
    final timings = [
      for (final row in payload['timings']! as List)
        TafsirTiming(
          fileName: TimedTafsirReciter.fileNameFor(row[0] as String),
          surahNumber: row[1] as int,
          ayahNumber: row[2] as int,
          startMs: row[3] as int,
          endMs: row[4] as int,
        ),
    ];
    if (timings.isEmpty ||
        versionOf(timings) != version) {
      throw FormatException('tafsir/${set.id} is not $version');
    }
    return timings;
  }

  /// The version of a set, as the publisher computes it. [timings] are in
  /// Mushaf order, each ayah once.
  static String versionOf(List<TafsirTiming> timings) {
    final text = StringBuffer('$fileName\n');
    for (final t in timings) {
      final lesson = t.fileName.split('.').first;
      text.write(
        '$lesson,${t.surahNumber},${t.ayahNumber},${t.startMs},${t.endMs}\n',
      );
    }
    return sha256.convert(utf8.encode(text.toString())).toString();
  }
}
