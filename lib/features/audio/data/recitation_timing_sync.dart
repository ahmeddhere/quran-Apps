import 'audio_catalog.dart';
import 'gapless_reciters.dart';
import 'recitation_timing_database_data_source.dart';
import 'timing_files.dart';

/// Brings `recitation_timings` up to date with the gapless reciters' timings
/// published on the server (see [TimingFiles]).
///
/// Each reciter is one file, `quran/<his catalog id>.json` (Juhany, catalog
/// 51, is `quran/51.json`), with every ayah of the reciter.
/// On the phone his timings are kept under his own id (`Reciter.id`, 101 for
/// Juhany), which is what playback looks them up by.
///
/// Only reciters in [GaplessReciters] are taken: a set the app has no audio
/// URL for is no use to it. A reciter the manifest no longer lists has his
/// timings dropped, which hides him again. Nothing is fatal: a failure leaves
/// the timings as they were.
class RecitationTimingSync {
  final TimingFiles _server;
  final RecitationTimingDatabaseDataSource _timings;

  RecitationTimingSync({
    required TimingFiles server,
    required RecitationTimingDatabaseDataSource timings,
  }) : _server = server,
       _timings = timings;

  /// The set id a gapless reciter's timings are published under (of
  /// [TimingKind.quran]): his catalog id.
  static int setIdOf(int reciterId) => AudioCatalog.quranCatalogId(reciterId);

  /// Checks the server once and applies every changed reciter. Returns the ids
  /// whose timings changed; throws on any failure, having applied whatever
  /// reciters came before it.
  Future<List<int>> sync() async {
    final known = [for (final r in GaplessReciters.all) r.id];
    final published = <int, PublishedTimingSet>{};
    for (final id in known) {
      final set = await _server.set(TimingKind.quran, setIdOf(id));
      if (set != null) published[id] = set;
    }

    final held = await _timings.versions();
    final updated = <int>[];
    for (final id in known) {
      final set = published[id];
      final heldVersion = held[id];
      if (set == null) {
        if (heldVersion == null) continue;
        await _timings.replaceReciter(id, const []);
      } else {
        if (heldVersion == set.version) continue;
        await _timings.replaceReciter(id, await _download(id, set));
      }
      updated.add(id);
    }
    return updated;
  }

  /// [reciterId]'s timings, checked to be exactly the [version] asked for.
  Future<List<RecitationTiming>> _download(
    int reciterId,
    PublishedTimingSet set,
  ) async {
    final version = set.version;
    final payload = await _server.file(set);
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
