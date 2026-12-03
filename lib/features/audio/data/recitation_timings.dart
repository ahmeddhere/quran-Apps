import 'dart:isolate';

import '../domain/ayah_position.dart';
import 'recitation_timing_database_data_source.dart';

typedef _Spans = Map<int, Map<AyahPosition, ({int startMs, int endMs})>>;

/// Every gapless reciter's ayah timings, held in memory.
///
/// Playback asks "where is this ayah in its surah file" synchronously, on
/// every ayah (see `AudioQueue.clipFor`), and the reciter list asks which
/// gapless reciters are playable at all — so the table is held whole and read
/// again after a sync changes it, never per lookup.
///
/// Thirteen reciters are 81k entries, too many to make a launch wait for. So
/// startup awaits [loadReciterIds] (who is on offer) and [loadReciter] for the
/// one reciter in use, and leaves the rest to a [reload] behind the first
/// screen; [ready] is when that is done.
class RecitationTimings {
  final RecitationTimingDatabaseDataSource? _source;

  _Spans _byReciter = {};

  /// Reciters known to have timings that are not in [_byReciter] yet.
  Set<int> _notYetLoaded = const {};

  Future<void> _reloading = Future.value();

  /// Completes, never with an error, once no [reload] is running.
  Future<void> get ready => _reloading;

  RecitationTimings(RecitationTimingDatabaseDataSource source)
    : _source = source;

  /// Timings given directly, with no database behind them — for tests.
  RecitationTimings.fixed(Map<int, List<RecitationTiming>> timings)
    : _source = null,
      _byReciter = _spansOf(timings);

  /// Learns which reciters have timings, without reading the timings.
  Future<void> loadReciterIds() async {
    final source = _source;
    if (source == null) return;
    _notYetLoaded = await source.reciterIds();
  }

  /// Reads [reciterId]'s timings alone.
  Future<void> loadReciter(int reciterId) async {
    final spans = await _read(reciterId: reciterId);
    if (spans != null) _byReciter = {..._byReciter, ...spans};
  }

  /// Re-reads every reciter's timings from the database. One at a time, in
  /// the order asked for, so a slow early read can never land over a newer
  /// one.
  Future<void> reload() {
    final run = _reloading.then((_) async {
      final spans = await _read();
      if (spans == null) return;
      _byReciter = spans;
      _notYetLoaded = const {};
    });
    _reloading = run.then((_) {}, onError: (_) {});
    return run;
  }

  Future<_Spans?> _read({int? reciterId}) async {
    final source = _source;
    if (source == null) return null;
    final packed = await source.readPacked(reciterId: reciterId);
    return _buildElsewhere(packed);
  }

  /// [_spansOf] on another isolate. Static, so the closure sent there holds
  /// only the rows — never this object and its database.
  static Future<_Spans> _buildElsewhere(List<PackedSurahTimings> packed) =>
      Isolate.run(
        () => _spansOf(RecitationTimingDatabaseDataSource.unpack(packed)),
      );

  /// Whether [reciterId] has any timings — what makes a gapless reciter
  /// appear in the reciter lists.
  bool hasTimings(int reciterId) =>
      _byReciter[reciterId]?.isNotEmpty ?? _notYetLoaded.contains(reciterId);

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

  static _Spans _spansOf(Map<int, List<RecitationTiming>> timings) {
    return {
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
