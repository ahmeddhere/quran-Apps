import '../../../core/constants/mushaf.dart';
import '../../settings/domain/scrolling_mode.dart';
import 'quran_metadata_repository.dart';

/// One unit of the Mushaf under some [ScrollingMode] — a volume, a Juz', a
/// Xisbi or a group of Juz' — reduced to the only thing the reader needs from
/// it: where it begins.
class ReadingSegment {
  /// Position among its own kind, 1-based: Juz' 7, Xisbi 14, Sedex Juz 3.
  final int number;

  /// Label for the unit, e.g. "Juz' 7" or "Jalad Sabti".
  final String label;

  final int startPage;

  /// Last page of the unit.
  ///
  /// Informational only — segments of some units share a page with their
  /// neighbour, so [ReadingSegments.containing] resolves a reading position by
  /// start page rather than by testing this range.
  final int endPage;

  const ReadingSegment({
    required this.number,
    required this.label,
    required this.startPage,
    required this.endPage,
  });
}

/// The Mushaf cut into whichever unit a [ScrollingMode] reads by.
///
/// Where the boundary data comes from — all of it out of `assets/quran.db`,
/// through [QuranMetadataRepository]'s in-memory cache, so building this costs
/// no I/O and it can be rebuilt on the frame a mode changes:
///
///  * Jalad — the `jalad` table (7 rows), page range and volume name.
///  * Juz'   — the `juz` table (30 rows).
///  * Thuluth, Sedex Juz, Laba Juz — groups of 10, 3 and 2 consecutive Juz'
///    rows respectively (3, 10 and 15 segments).
///  * Xisbi — the `hizb` table (60 rows).
class ReadingSegments {
  /// Juz' grouped per Thuluth, Sedex Juz and Laba Juz respectively.
  static const int _juzPerThuluth = 10;
  static const int _juzPerSedexJuz = 3;
  static const int _juzPerLabaJuz = 2;

  /// In ascending page order, and never empty for a snapping mode: a database
  /// missing the rows for a unit degrades to one segment covering the whole
  /// Mushaf rather than to no boundaries at all.
  final List<ReadingSegment> segments;

  const ReadingSegments(this.segments);

  /// Empty of boundaries — the starting point before a mode has resolved any.
  static const ReadingSegments none = ReadingSegments(<ReadingSegment>[]);

  static ReadingSegments forMode(
    QuranMetadataRepository repository,
    ScrollingMode mode,
  ) {
    final segments = switch (mode) {
      ScrollingMode.continuous => const <ReadingSegment>[],
      ScrollingMode.thuluth => _groupedJuzSegments(
        repository,
        juzPerGroup: _juzPerThuluth,
        label: 'Thuluth',
      ),
      ScrollingMode.jalad => [
        for (final jalad in repository.getJaladList())
          ReadingSegment(
            number: jalad.number,
            label: 'Jalad ${jalad.name}',
            startPage: jalad.startPage,
            endPage: jalad.endPage,
          ),
      ],
      ScrollingMode.sedexJuz => _groupedJuzSegments(
        repository,
        juzPerGroup: _juzPerSedexJuz,
        label: 'Sedex Juz',
      ),
      ScrollingMode.labaJuz => _groupedJuzSegments(
        repository,
        juzPerGroup: _juzPerLabaJuz,
        label: 'Laba Juz',
      ),
      ScrollingMode.juz => [
        for (final juz in repository.getJuzList())
          ReadingSegment(
            number: juz.number,
            label: "Juz' ${juz.number}",
            startPage: juz.startPage,
            endPage: juz.endPage,
          ),
      ],
      ScrollingMode.xisbi => [
        for (final hizb in repository.getHizbList())
          ReadingSegment(
            number: hizb.number,
            label: 'Xisbi ${hizb.number}',
            startPage: hizb.startPage,
            endPage: hizb.endPage,
          ),
      ],
    };

    if (mode.snapsToBoundaries && segments.isEmpty) {
      return const ReadingSegments(<ReadingSegment>[
        ReadingSegment(
          number: 1,
          label: 'Mushaf',
          startPage: Mushaf.firstPage,
          endPage: Mushaf.lastPage,
        ),
      ]);
    }

    return ReadingSegments(List.unmodifiable(segments));
  }

  /// The segment [page] is being read in: the last one that opens at or before
  /// it. Null when there are no boundaries at all, or when [page] falls
  /// before the first one.
  ///
  /// Resolved by start page rather than by testing a page range because
  /// neighbouring segments of some units share a page — a Surah opens partway
  /// down the page the one before it ends on, and so does a Maqra' — and a
  /// shared page belongs, for reading purposes, to whichever unit opened last
  /// on it.
  ReadingSegment? containing(int page) {
    ReadingSegment? found;
    for (final segment in segments) {
      if (segment.startPage > page) break;
      found = segment;
    }
    return found;
  }

  /// The unit after [segment], or null when it is the last of its kind and
  /// there is no more Mushaf to carry the reader into.
  ///
  /// Matched on [ReadingSegment.number] rather than on identity, so a segment
  /// resolved from an earlier build of this list still finds its successor.
  ReadingSegment? after(ReadingSegment segment) {
    final index = segments.indexWhere((s) => s.number == segment.number);
    if (index < 0 || index + 1 >= segments.length) return null;
    return segments[index + 1];
  }

  /// The page the reader should be sitting on to be at the top of the unit
  /// holding [page] — the boundary nearest at or before the current position,
  /// so switching mode never skips past unread text the way snapping forward
  /// to the *next* boundary would.
  ///
  /// Null when there is nothing to snap to: no boundaries, or [page] is
  /// already on one.
  int? boundaryPageFor(int page) {
    final segment = containing(page);
    if (segment == null || segment.startPage == page) return null;
    return segment.startPage;
  }

  /// [juzPerGroup] consecutive Juz' collapsed into one segment, labelled
  /// "[label] N" — what Thuluth (10 Juz' a group), Sedex Juz (3) and Laba Juz
  /// (2) all are, at different group sizes.
  static List<ReadingSegment> _groupedJuzSegments(
    QuranMetadataRepository repository, {
    required int juzPerGroup,
    required String label,
  }) {
    final juzList = repository.getJuzList();
    if (juzList.isEmpty) return const <ReadingSegment>[];

    return [
      for (var i = 0; i < juzList.length; i += juzPerGroup)
        ReadingSegment(
          number: (i ~/ juzPerGroup) + 1,
          label: '$label ${(i ~/ juzPerGroup) + 1}',
          startPage: juzList[i].startPage,
          // The last group can be short if the table doesn't divide evenly —
          // end on whatever Juz' actually closes it.
          endPage: juzList[(i + juzPerGroup - 1).clamp(0, juzList.length - 1)]
              .endPage,
        ),
    ];
  }
}
