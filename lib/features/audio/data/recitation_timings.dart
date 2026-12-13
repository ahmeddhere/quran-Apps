import 'dart:isolate';

import '../domain/ayah_position.dart';
import 'quran_app_timing_database.dart';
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
///
/// A reciter whose quran.app timing database is downloaded (see
/// [QuranAppTimingDatabase]) is timed by it, as in Quran for Android: an
/// ayah starts at its `time` and ends where the next one starts (or at the
/// surah's ayah-999 end marker). The synced table fills in whatever the
/// database leaves open — an ayah it lacks, or the last ayah's end where it
/// has no end marker.
class RecitationTimings {
  final RecitationTimingDatabaseDataSource? _source;

  /// Reads the downloaded quran.app databases, by reciter id — only
  /// [reciterId]'s when one is given.
  final Future<Map<int, List<AyahStartTime>>> Function({int? reciterId})?
  _localDatabases;

  /// The reciters that have a downloaded quran.app database.
  final Set<int> Function()? _localReciterIds;

  _Spans _byReciter = {};

  /// Reciters known to have timings that are not in [_byReciter] yet.
  Set<int> _notYetLoaded = const {};

  Future<void> _reloading = Future.value();

  /// Completes, never with an error, once no [reload] is running.
  Future<void> get ready => _reloading;

  RecitationTimings(
    RecitationTimingDatabaseDataSource source, {
    Future<Map<int, List<AyahStartTime>>> Function({int? reciterId})?
    localDatabases,
    Set<int> Function()? localReciterIds,
  }) : _source = source,
       _localDatabases = localDatabases,
       _localReciterIds = localReciterIds;

  /// Timings given directly, with no database behind them — for tests.
  RecitationTimings.fixed(
    Map<int, List<RecitationTiming>> timings, {
    Map<int, List<AyahStartTime>> starts = const {},
  }) : _source = null,
       _localDatabases = null,
       _localReciterIds = null {
    _byReciter = _spansOf(timings, starts);
  }

  /// Learns which reciters have timings, without reading the timings.
  Future<void> loadReciterIds() async {
    final source = _source;
    if (source == null) return;
    _notYetLoaded = {
      ...await source.reciterIds(),
      ...?_localReciterIds?.call(),
    };
  }

  /// Reads [reciterId]'s timings alone.
  Future<void> loadReciter(int reciterId) async {
    final spans = await _read(reciterId: reciterId);
    if (spans != null) _byReciter = {..._byReciter, ...spans};
  }

  /// Re-reads every reciter's timings from the database, and the
  /// downloaded quran.app databases. One at a time, in the order asked for,
  /// so a slow early read can never land over a newer one.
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
    var starts = const <int, List<AyahStartTime>>{};
    try {
      starts = await _localDatabases?.call(reciterId: reciterId) ?? starts;
    } on Object catch (_) {
      // A database that cannot be read leaves the synced timings in charge.
    }
    return _buildElsewhere(packed, starts);
  }

  /// [_spansOf] on another isolate. Static, so the closure sent there holds
  /// only the rows — never this object and its database.
  static Future<_Spans> _buildElsewhere(
    List<PackedSurahTimings> packed,
    Map<int, List<AyahStartTime>> starts,
  ) => Isolate.run(
    () => _spansOf(RecitationTimingDatabaseDataSource.unpack(packed), starts),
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

  static _Spans _spansOf(
    Map<int, List<RecitationTiming>> timings,
    Map<int, List<AyahStartTime>> starts,
  ) {
    final byReciter = {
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
    for (final MapEntry(key: reciterId, value: rows) in starts.entries) {
      final spans = byReciter[reciterId] ??= {};
      spans.addAll(_spansFromStarts(rows, spans));
    }
    return byReciter;
  }

  /// Ayah spans from a quran.app database's start times: each ayah ends
  /// where the next one starts, the last at the ayah-999 end marker, or —
  /// with no marker — where [synced] says it ends. An ayah whose end cannot
  /// be known is left out, so [synced]'s span for it stays.
  static Map<AyahPosition, ({int startMs, int endMs})> _spansFromStarts(
    List<AyahStartTime> rows,
    Map<AyahPosition, ({int startMs, int endMs})> synced,
  ) {
    final bySurah = <int, List<AyahStartTime>>{};
    for (final row in rows) {
      (bySurah[row.surah] ??= []).add(row);
    }
    final spans = <AyahPosition, ({int startMs, int endMs})>{};
    for (final MapEntry(key: surah, value: ayahs) in bySurah.entries) {
      ayahs.sort((a, b) => a.ayah.compareTo(b.ayah));
      for (var i = 0; i < ayahs.length; i++) {
        final row = ayahs[i];
        if (row.ayah == QuranAppTimingDatabase.endMarkerAyah) continue;
        final position = AyahPosition(surah, row.ayah);
        final endMs = i + 1 < ayahs.length
            ? ayahs[i + 1].timeMs
            : synced[position]?.endMs;
        if (endMs == null || row.timeMs < 0 || row.timeMs >= endMs) continue;
        spans[position] = (startMs: row.timeMs, endMs: endMs);
      }
    }
    return spans;
  }
}
