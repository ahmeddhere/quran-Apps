import '../../quran/domain/juz.dart';
import '../../quran/domain/quran_metadata_repository.dart';
import '../../quran/domain/quran_page.dart';
import '../../quran/domain/surah.dart';
import '../../settings/domain/download_amount.dart';

/// The ayah range one reciter selection should fetch, sized by
/// [DownloadAmount] and anchored wherever playback currently sits.
///
/// Kept apart from `AudioQueue`: the queue's own `startAyah`/`endAyah` are
/// the whole session's playable bounds (next/previous wrap, repeat), and do
/// not shrink just because only a page's worth of audio has actually been
/// fetched — this only answers "how much to download right now," for
/// `GappedDownloadStrategy`.
class DownloadRange {
  final int startSurah;
  final int startAyah;
  final int endSurah;
  final int endAyah;

  const DownloadRange({
    required this.startSurah,
    required this.startAyah,
    required this.endSurah,
    required this.endAyah,
  });

  /// The range to fetch for [amount], anchored at [surah]/[ayah] — wherever
  /// `AudioPlaybackService` currently sits, or the queue's own start before
  /// anything has played yet.
  factory DownloadRange.forAmount(
    DownloadAmount amount, {
    required int surah,
    required int ayah,
    required QuranMetadataRepository quranMetadata,
  }) {
    switch (amount) {
      case DownloadAmount.page:
        return _forPage(surah, ayah, quranMetadata);
      case DownloadAmount.surahs:
        return _forSurah(surah, quranMetadata);
      case DownloadAmount.juz:
        return _forJuz(surah, ayah, quranMetadata);
    }
  }

  /// Every ayah from the start of [fromPage] to the end of [toPage], inclusive
  /// — the span a look-ahead fetch covers.
  factory DownloadRange.pages(
    int fromPage,
    int toPage,
    QuranMetadataRepository quranMetadata,
  ) {
    final first = quranMetadata.getPage(fromPage);
    final (endSurah, endAyah) = toPage < quranMetadata.getPages().length
        ? _ayahBefore(
            _startOf(quranMetadata.getPage(toPage + 1)),
            quranMetadata.getSurahs(),
          )
        : _lastAyahOfQuran(quranMetadata);
    return DownloadRange(
      startSurah: first.startSurahId,
      startAyah: first.startAyahNumber,
      endSurah: endSurah,
      endAyah: endAyah,
    );
  }

  static DownloadRange _forPage(
    int surah,
    int ayah,
    QuranMetadataRepository quranMetadata,
  ) {
    final pageNumber = quranMetadata.pageForAyah(surah, ayah);
    final page = quranMetadata.getPage(pageNumber);
    final totalPages = quranMetadata.getPages().length;

    final (endSurah, endAyah) = pageNumber < totalPages
        ? _ayahBefore(
            _startOf(quranMetadata.getPage(pageNumber + 1)),
            quranMetadata.getSurahs(),
          )
        : _lastAyahOfQuran(quranMetadata);

    return DownloadRange(
      startSurah: page.startSurahId,
      startAyah: page.startAyahNumber,
      endSurah: endSurah,
      endAyah: endAyah,
    );
  }

  static DownloadRange _forSurah(
    int surah,
    QuranMetadataRepository quranMetadata,
  ) {
    final match = _surahByNumber(surah, quranMetadata.getSurahs());
    return DownloadRange(
      startSurah: match.number,
      startAyah: 1,
      endSurah: match.number,
      endAyah: match.ayahCount,
    );
  }

  static DownloadRange _forJuz(
    int surah,
    int ayah,
    QuranMetadataRepository quranMetadata,
  ) {
    final pageNumber = quranMetadata.pageForAyah(surah, ayah);
    final juzNumber = quranMetadata.getPage(pageNumber).juzNumber;
    final juzList = quranMetadata.getJuzList();
    final current = _juzByNumber(juzNumber, juzList);

    Juz? next;
    for (final juz in juzList) {
      if (juz.number == juzNumber + 1) {
        next = juz;
        break;
      }
    }

    final (endSurah, endAyah) = next == null
        ? _lastAyahOfQuran(quranMetadata)
        : _ayahBefore((
            next.startSurahId,
            next.startAyahNumber,
          ), quranMetadata.getSurahs());

    return DownloadRange(
      startSurah: current.startSurahId,
      startAyah: current.startAyahNumber,
      endSurah: endSurah,
      endAyah: endAyah,
    );
  }

  static (int, int) _startOf(QuranPage page) =>
      (page.startSurahId, page.startAyahNumber);

  static Surah _surahByNumber(int number, List<Surah> surahs) {
    for (final surah in surahs) {
      if (surah.number == number) return surah;
    }
    return surahs.first;
  }

  static Juz _juzByNumber(int number, List<Juz> juzList) {
    for (final juz in juzList) {
      if (juz.number == number) return juz;
    }
    return juzList.first;
  }

  /// The ayah immediately before [position] in Mushaf order, crossing back
  /// into the previous surah's last ayah when [position] is a surah's first
  /// — the same "no ayah before Surah 1 Ayah 1" floor [_lastAyahOfQuran]'s
  /// callers already avoid by never asking for it.
  static (int, int) _ayahBefore((int, int) position, List<Surah> surahs) {
    final (surah, ayah) = position;
    if (ayah > 1) return (surah, ayah - 1);
    final index = surahs.indexWhere((s) => s.number == surah);
    if (index <= 0) return (surah, 1);
    final previous = surahs[index - 1];
    return (previous.number, previous.ayahCount);
  }

  static (int, int) _lastAyahOfQuran(QuranMetadataRepository quranMetadata) {
    final last = quranMetadata.getSurahs().last;
    return (last.number, last.ayahCount);
  }
}
