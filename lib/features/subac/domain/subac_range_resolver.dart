import '../../audio/domain/ayah_position.dart';
import '../../quran/domain/juz.dart';
import '../../quran/domain/quran_metadata_repository.dart';
import '../../quran/domain/quran_page.dart';
import 'subac_setup.dart';

/// The inclusive ayah range one Subac session alternates over.
typedef SubacRangeBounds = ({AyahPosition start, AyahPosition end});

/// Turns the saved range choice, the saved start-position choice, and the
/// reader's current page into the concrete inclusive ayah range a Subac session
/// runs over, using the app's existing Quran / Juz' / page metadata.
///
/// The reader's Subac icon resolves through here so the page/Surah/Juz'
/// boundary maths lives in one place and can be tested without a widget.
class SubacRangeResolver {
  final QuranMetadataRepository _metadata;

  const SubacRangeResolver(this._metadata);

  /// The range the Subac icon starts.
  ///
  /// [startFrom] decides the **start**:
  /// - [SubacStartFrom.currentPage] — the first ayah printed on [currentPage],
  ///   whatever [mode] is.
  /// - [SubacStartFrom.selectedRange] — the true opening of the unit [mode]
  ///   names: the current page's first ayah in [SubacRangeMode.page], ayah 1 of
  ///   the current page's Surah in [SubacRangeMode.surah], the opening verse of
  ///   the current page's Juz' in [SubacRangeMode.juz] — even when that verse
  ///   sits partway down an earlier page.
  ///
  /// [mode] decides the **end**:
  /// - [SubacRangeMode.page] — the ayah immediately before the next page.
  /// - [SubacRangeMode.surah] — the last ayah of the Surah [currentPage] is in.
  /// - [SubacRangeMode.juz] — the last ayah of the Juz' [currentPage] is in.
  ///
  /// Null when the metadata needed for the chosen mode or start is unavailable.
  SubacRangeBounds? forStart(
    SubacRangeMode mode,
    SubacStartFrom startFrom,
    int currentPage,
  ) {
    final start = _startFor(mode, startFrom, currentPage);
    final end = _endForMode(mode, currentPage);
    if (start == null || end == null) return null;
    return _ordered(start, end);
  }

  /// The range a Subac session starting at [start] — an ayah picked directly
  /// rather than resolved from the saved start-position choice — runs over.
  /// [mode] still decides the **end** exactly as [forStart] does; only where
  /// the session begins differs. Used by the ayah hold menu's own Subac
  /// tile, where the reader has already picked the start by holding a
  /// specific ayah.
  ///
  /// Null when the metadata needed for the chosen mode is unavailable.
  SubacRangeBounds? forAyah(
    SubacRangeMode mode,
    AyahPosition start,
    int currentPage,
  ) {
    final end = _endForMode(mode, currentPage);
    if (end == null) return null;
    return _ordered(start, end);
  }

  /// Where a session begins, for the saved [startFrom] / [mode] on [currentPage].
  AyahPosition? _startFor(
    SubacRangeMode mode,
    SubacStartFrom startFrom,
    int currentPage,
  ) {
    if (startFrom == SubacStartFrom.currentPage) {
      return wholeCurrentPage(currentPage)?.start;
    }
    switch (mode) {
      case SubacRangeMode.page:
        return wholeCurrentPage(currentPage)?.start;
      case SubacRangeMode.surah:
        if (_metadata.getSurahs().isEmpty) return null;
        return AyahPosition(_metadata.getSurahForPage(currentPage).number, 1);
      case SubacRangeMode.juz:
        final juz = _juzByNumber(_metadata.getPage(currentPage).juzNumber);
        if (juz == null) return null;
        return AyahPosition(juz.startSurahId, juz.startAyahNumber);
    }
  }

  /// Where a session on [currentPage] ends, for the saved range [mode].
  AyahPosition? _endForMode(SubacRangeMode mode, int currentPage) {
    switch (mode) {
      case SubacRangeMode.page:
        return wholeCurrentPage(currentPage)?.end;
      case SubacRangeMode.surah:
        if (_metadata.getSurahs().isEmpty) return null;
        final surah = _metadata.getSurahForPage(currentPage);
        return AyahPosition(surah.number, surah.ayahCount);
      case SubacRangeMode.juz:
        final page = _metadata.getPage(currentPage);
        return juzEndPosition(page.juzNumber);
    }
  }

  /// Just the ayahs printed on [currentPage]: its first ayah through the ayah
  /// immediately before the next page begins — or the last ayah of the Mushaf
  /// when [currentPage] is the last page.
  ///
  /// Null when there is no Surah metadata to bound the last page against.
  SubacRangeBounds? wholeCurrentPage(int currentPage) {
    final surahs = _metadata.getSurahs();
    if (surahs.isEmpty) return null;
    final page = _metadata.getPage(currentPage);
    final start = AyahPosition(page.startSurahId, page.startAyahNumber);

    QuranPage? nextPage;
    for (final candidate in _metadata.getPages()) {
      if (candidate.pageNumber <= page.pageNumber) continue;
      if (nextPage == null || candidate.pageNumber < nextPage.pageNumber) {
        nextPage = candidate;
      }
    }

    final end = nextPage == null
        ? AyahPosition(surahs.last.number, surahs.last.ayahCount)
        : _ayahBefore(nextPage.startSurahId, nextPage.startAyahNumber);
    return _ordered(start, end);
  }

  /// The last ayah of Juz' [juzNumber] — the ayah immediately before the next
  /// Juz' opens, or the final ayah of the Mushaf for Juz' 30 (and for any
  /// Juz' with no successor in the metadata).
  ///
  /// Null only when there is no Surah or Juz' metadata to answer from.
  AyahPosition? juzEndPosition(int juzNumber) {
    final surahs = _metadata.getSurahs();
    if (surahs.isEmpty) return null;
    if (_metadata.getJuzList().isEmpty) return null;

    final next = juzNumber >= 30 ? null : _juzByNumber(juzNumber + 1);
    if (next == null) {
      final last = surahs.last;
      return AyahPosition(last.number, last.ayahCount);
    }
    return _ayahBefore(next.startSurahId, next.startAyahNumber);
  }

  /// The ayah immediately before [surahId]:[ayahNumber] in Mushaf order,
  /// stepping back into the previous Surah when [ayahNumber] is its first.
  AyahPosition _ayahBefore(int surahId, int ayahNumber) {
    if (ayahNumber > 1) return AyahPosition(surahId, ayahNumber - 1);
    final surahs = _metadata.getSurahs();
    final index = surahs.indexWhere((s) => s.number == surahId);
    if (index <= 0) return AyahPosition(surahId, 1);
    final previous = surahs[index - 1];
    return AyahPosition(previous.number, previous.ayahCount);
  }

  Juz? _juzByNumber(int number) {
    for (final juz in _metadata.getJuzList()) {
      if (juz.number == number) return juz;
    }
    return null;
  }

  SubacRangeBounds _ordered(AyahPosition a, AyahPosition b) {
    final aBeforeB =
        a.surah < b.surah || (a.surah == b.surah && a.ayah <= b.ayah);
    return aBeforeB ? (start: a, end: b) : (start: b, end: a);
  }
}
