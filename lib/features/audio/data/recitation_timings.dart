import '../domain/ayah_position.dart';
import 'recitation_timing_database_data_source.dart';

/// Every gapless reciter's ayah timings, held in memory.
///
/// Playback asks "where is this ayah in its surah file" synchronously, on
/// every ayah (see `AudioQueue.clipFor`), and the reciter list asks which
/// gapless reciters are playable at all — so the table is read once at
/// startup and again after a sync changes it, never per lookup. Three
/// reciters' worth is ~19k small entries.
class RecitationTimings {
  final RecitationTimingDatabaseDataSource? _source;

  Map<int, Map<AyahPosition, ({int startMs, int endMs})>> _byReciter = {};

  RecitationTimings(RecitationTimingDatabaseDataSource source)
    : _source = source;

  /// Timings given directly, with no database behind them — for tests.
  RecitationTimings.fixed(Map<int, List<RecitationTiming>> timings)
    : _source = null {
    _set(timings);
  }

  /// Re-reads every reciter's timings from the database.
  Future<void> reload() async {
    final source = _source;
    if (source == null) return;
    _set(await source.readAll());
  }

  /// Whether [reciterId] has any timings — what makes a gapless reciter
  /// appear in the reciter lists.
  bool hasTimings(int reciterId) => _byReciter[reciterId]?.isNotEmpty ?? false;

  /// Where [surah]:[ayah] sits in its surah file for [reciterId], or null if
  /// there is no usable timing for it.
  ({Duration start, Duration end})? spanOf(int reciterId, int surah, int ayah) {
    final span = _byReciter[reciterId]?[AyahPosition(surah, ayah)];
    if (span == null) return null;
    return (
      start: Duration(milliseconds: span.startMs),
      end: Duration(milliseconds: span.endMs),
    );
  }

  void _set(Map<int, List<RecitationTiming>> timings) {
    _byReciter = {
      for (final MapEntry(key: reciterId, value: rows) in timings.entries)
        reciterId: {
          for (final t in rows)
            // A span that ends before it starts could never be clipped to;
            // leaving it out makes that ayah read as not playable instead.
            if (0 <= t.startMs && t.startMs < t.endMs)
              AyahPosition(t.surah, t.ayah): (
                startMs: t.startMs,
                endMs: t.endMs,
              ),
        },
    };
  }
}
