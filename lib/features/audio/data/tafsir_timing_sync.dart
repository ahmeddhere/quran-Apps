import '../domain/tafsir_timing.dart';
import 'tafsir_timing_database_data_source.dart';
import 'tafsir_timing_table.dart';
import 'timing_files.dart';

/// Brings Sheekh Abdiqani's rows of `tafsir_timings` up to date with the
/// timings published on the server (see [TimingFiles]), so a corrected or new
/// timing JSON reaches phones without a new build — see
/// `tool/publish_tafsir_timings.py` and `tool/publish_timings.py`.
///
/// He is `tafsir/1` (his catalog id), published per audio file. The
/// manifest lists each file's version — a hash of its timings, see
/// [TafsirTimingDatabaseDataSource.fileVersion] — and this phone computes the
/// same from the rows it holds, so only files that differ are downloaded:
/// correcting one file costs one small request, and an install whose bundled
/// seed already matches downloads nothing. A file the manifest no longer
/// lists is dropped. Nothing is fatal: no connection, a 404, a bad body —
/// each leaves the timings exactly as they were (the bundled seed, or the
/// last good sync).
class TafsirTimingSync {
  /// His set, of [TimingKind.tafsir]: his catalog id.
  static const int setId = TafsirReciterTable.abdiqaniCayniId;

  final TimingFiles _server;
  final TafsirTimingDatabaseDataSource _timings;

  TafsirTimingSync({
    required TimingFiles server,
    required TafsirTimingDatabaseDataSource timings,
  }) : _server = server,
       _timings = timings;

  /// Checks the server once and applies every changed file. Returns the ids
  /// of the reciters whose timings were replaced (his, or none); throws on any
  /// failure, keeping his timings as they were.
  Future<List<int>> sync() async {
    final set = await _server.set(TimingKind.tafsir, setId);
    // Not listed: more likely a bad publish than his tafsir taken back.
    if (set == null) return const [];
    // An empty list would silently take his tafsir away; a bad publish should
    // be fixed on the server, not obeyed.
    if (set.files.isEmpty) {
      throw const FormatException(
        'timing manifest lists no files for tafsir/1',
      );
    }
    const id = TafsirReciterTable.abdiqaniCayniId;
    final held = await _timings.fileVersionsForReciter(id);
    final changed = {
      for (final MapEntry(key: name, value: version) in set.files.entries)
        if (held[name] != version) name: version,
    };
    final removed = held.keys.toSet().difference(set.files.keys.toSet());
    if (changed.isEmpty && removed.isEmpty) return const [];

    // Everything is downloaded and checked before anything is written, so a
    // failure part-way keeps him exactly as he was.
    final replace = <String, List<TafsirTiming>>{};
    for (final MapEntry(key: name, value: version) in changed.entries) {
      replace[name] = await _downloadFile(set, name, version);
    }
    await _timings.applyFiles(
      reciterId: id,
      name: TafsirReciterTable.abdiqaniCayniName,
      replace: replace,
      remove: removed,
    );
    return const [id];
  }

  /// One audio file's timings, checked to be exactly the [version] asked for.
  Future<List<TafsirTiming>> _downloadFile(
    PublishedTimingSet set,
    String fileName,
    String version,
  ) async {
    final payload = await _server.file(set, fileName);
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
