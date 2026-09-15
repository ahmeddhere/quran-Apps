import '../../../core/constants/mushaf.dart';
import '../../settings/domain/scrolling_mode.dart';
import 'quran_metadata_repository.dart';

/// One unit of the Mushaf under some [ScrollingMode] — a volume, a Juz', a
/// Hizb, a Maqra' or a Surah — reduced to the only thing the reader needs
/// from it: where it begins.
class ReadingSegment {
  /// Position among its own kind, 1-based: Juz' 7, Hizb 14, Surah 36.
  final int number;

  /// Label for the unit, e.g. "Juz' 7" or "Jalad Sabti".
  final String label;

  final int startPage;

  /// Last page of the unit.
  ///
  /// Informational only — segments of some units share a page with their
  /// neighbour (a Surah opens partway down the page the one before it ends
  /// on), so [ReadingSegments.containing] resolves a reading position by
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
///  * Maqra' — the `maqra` table (240 rows).
///  * Surah  — `surahs.start_page` (114 rows).
///  * Hizb   — `assets/quran.db` currently holds six tables (`surahs`, `pages`,
///    `juz`, `maqra`, `jalad`, `quran_text`) and none of them is a `hizb`
///    table, so the 60 boundaries are *derived* from the Maqra' rows: a Hizb
///    is four consecutive Maqra' (240 Maqra' = 60 Hizb × 4), and the database
///    holds exactly eight Maqra' per Juz', so every Hizb boundary lands on a
///    Maqra' boundary and the arithmetic is exact. When the upstream
///    `assets/Database.sql` dump's own hizb rows are carried through
///    `tool/build_quran_db.py` into a `hizb` table, read it here instead of
///    deriving.
class ReadingSegments {
  /// Maqra' per Hizb — see the derivation note above.
  static const int _maqraPerHizb = 4;

  /// In ascending page order, and never empty for a snapping mode: a database
  /// missing the rows for a unit degrades to one segment covering the whole
  /// Mushaf rather than to no boundaries at all.
  final List<ReadingSegment> segments;

  const ReadingSegments(this.segments);

  /// Empty of boundaries — what [ScrollingMode.continuous] resolves to, and
  /// what [containing] returns nothing from.
  static const ReadingSegments none = ReadingSegments(<ReadingSegment>[]);

  static ReadingSegments forMode(
    QuranMetadataRepository repository,
    ScrollingMode mode,
  ) {
    final segments = switch (mode) {
      ScrollingMode.continuous => const <ReadingSegment>[],
      ScrollingMode.jalad => [
        for (final jalad in repository.getJaladList())
          ReadingSegment(
            number: jalad.number,
            label: 'Jalad ${jalad.name}',
            startPage: jalad.startPage,
            endPage: jalad.endPage,
          ),
      ],
      ScrollingMode.juz => [
        for (final juz in repository.getJuzList())
          ReadingSegment(
            number: juz.number,
            label: "Juz' ${juz.number}",
            startPage: juz.startPage,
            endPage: juz.endPage,
          ),
      ],
      ScrollingMode.hizb => _deriveHizb(repository),
      ScrollingMode.maqra => [
        for (final maqra in repository.getMaqraList())
          ReadingSegment(
            number: maqra.number,
            // Stated within its own Juz' (1..8), the way the index and the
            // marker popup already label a Maqra' — see `readerMarkerLabelFor`.
            label:
                "Maqra' "
                '${_positionInJuz(repository, maqra.juzNumber, maqra.number)}',
            startPage: maqra.startPage,
            endPage: maqra.endPage,
          ),
      ],
      ScrollingMode.surah => _surahSegments(repository),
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
  /// it. Null when there are no boundaries at all ([ScrollingMode.continuous]),
  /// or when [page] falls before the first one.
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

  static List<ReadingSegment> _deriveHizb(QuranMetadataRepository repository) {
    final maqraList = repository.getMaqraList();
    if (maqraList.isEmpty) return const <ReadingSegment>[];

    return [
      for (var i = 0; i < maqraList.length; i += _maqraPerHizb)
        ReadingSegment(
          number: (i ~/ _maqraPerHizb) + 1,
          label: 'Hizb ${(i ~/ _maqraPerHizb) + 1}',
          startPage: maqraList[i].startPage,
          // The last group can be short of four if the table is incomplete —
          // end on whatever Maqra' actually closes it.
          endPage:
              maqraList[(i + _maqraPerHizb - 1).clamp(0, maqraList.length - 1)]
                  .endPage,
        ),
    ];
  }

  static List<ReadingSegment> _surahSegments(
    QuranMetadataRepository repository,
  ) {
    final surahs = repository.getSurahs();
    return [
      for (var i = 0; i < surahs.length; i++)
        ReadingSegment(
          number: surahs[i].number,
          label: surahs[i].displayTitle,
          startPage: surahs[i].startPage,
          // A Surah runs up to the page the next one opens on — the two share
          // that page whenever the boundary falls mid-page, which is the usual
          // case.
          endPage: i + 1 < surahs.length
              ? surahs[i + 1].startPage
              : Mushaf.lastPage,
        ),
    ];
  }

  /// A Maqra's place inside its own Juz', 1..8. Falls back to its Mushaf-wide
  /// number if the grouping has no row for it.
  static int _positionInJuz(
    QuranMetadataRepository repository,
    int juzNumber,
    int maqraNumber,
  ) {
    final ofJuz = repository.getMaqraForJuz(juzNumber);
    final index = ofJuz.indexWhere((maqra) => maqra.number == maqraNumber);
    return index < 0 ? maqraNumber : index + 1;
  }
}
