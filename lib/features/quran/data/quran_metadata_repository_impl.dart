import '../../../core/constants/mushaf.dart';
import '../../../core/utils/arabic_text.dart';
import '../domain/ayah.dart';
import '../domain/jalad.dart';
import '../domain/juz.dart';
import '../domain/maqra.dart';
import '../domain/quran_metadata_repository.dart';
import '../domain/quran_page.dart';
import '../domain/surah.dart';
import 'quran_database_data_source.dart';

/// SQLite-backed metadata repository.
///
/// Loads the page, Surah, Juz', Maqra' and Jalad rows into memory once, then
/// answers lookups from that cache. The dataset is small (well under a
/// megabyte) while the ayah text stays in the database and is queried on
/// demand.
class QuranMetadataRepositoryImpl implements QuranMetadataRepository {
  final QuranDatabaseDataSource _dataSource;

  QuranMetadataRepositoryImpl(this._dataSource);

  List<QuranPage> _pages = const [];
  List<Surah> _surahs = const [];
  List<Juz> _juzList = const [];
  List<Maqra> _maqraList = const [];
  List<Jalad> _jaladList = const [];

  /// Juz' number -> its Maqra' in Mushaf order. Grouped once at load, so the
  /// index screen never scans 240 rows per Juz' it draws.
  final Map<int, List<Maqra>> _maqraByJuz = {};

  /// Page number -> index into [_pages]; avoids a scan per lookup, and copes
  /// with a database that is missing rows.
  final Map<int, int> _pageIndexByNumber = {};

  /// Built on first search, then reused. Cached as a plain list rather than a
  /// future so that later searches await nothing at all — awaiting a future
  /// built during test setup would never resume inside a widget test's fake
  /// async zone.
  List<_IndexedAyah>? _searchIndex;

  @override
  Future<void> load() async {
    final pages = await _dataSource.getPages();
    final surahs = await _dataSource.getSurahs();
    final juzList = await _dataSource.getJuzList();
    final maqraList = await _dataSource.getMaqraList();
    final jaladList = await _dataSource.getJaladList();

    // Defensive: guarantee ascending order regardless of what the database
    // returns, so page N always renders the Nth page of the Mushaf and the
    // binary searches below stay valid.
    _pages = pages.sortedBy((page) => page.pageNumber);
    _surahs = surahs.sortedBy((surah) => surah.number);
    _juzList = juzList.sortedBy((juz) => juz.number);
    _maqraList = maqraList.sortedBy((maqra) => maqra.number);
    _jaladList = jaladList.sortedBy((jalad) => jalad.number);

    _maqraByJuz.clear();
    for (final maqra in _maqraList) {
      // Mushaf order is preserved inside each group because _maqraList is
      // already sorted, so a Juz' lists its portions first to last.
      (_maqraByJuz[maqra.juzNumber] ??= <Maqra>[]).add(maqra);
    }

    _pageIndexByNumber
      ..clear()
      ..addEntries([
        for (var i = 0; i < _pages.length; i++)
          MapEntry(_pages[i].pageNumber, i),
      ]);
  }

  @override
  List<QuranPage> getPages() => _pages;

  @override
  List<Surah> getSurahs() => _surahs;

  @override
  List<Juz> getJuzList() => _juzList;

  @override
  List<Maqra> getMaqraList() => _maqraList;

  @override
  List<Maqra> getMaqraForJuz(int juzNumber) =>
      _maqraByJuz[juzNumber] ?? const [];

  @override
  List<Jalad> getJaladList() => _jaladList;

  @override
  Jalad? getJalad(int number) {
    // Seven rows: a scan costs less than the index arithmetic would, and it
    // stays correct if a volume is ever renumbered.
    for (final jalad in _jaladList) {
      if (jalad.number == number) return jalad;
    }
    return null;
  }

  @override
  Maqra? maqraForPage(int pageNumber) {
    if (_maqraList.isEmpty) return null;
    final page = Mushaf.clampPage(pageNumber);
    // Maqra' start pages are non-decreasing, so the one holding a page is the
    // last that starts at or before it. Two Maqra' can share a page, and the
    // later of the two is the one that page belongs to going forward.
    final maqra = _maqraList.lastWhereAtOrBefore(
      (maqra) => maqra.startPage <= page,
    );
    return maqra.containsPage(page) ? maqra : null;
  }

  @override
  QuranPage getPage(int pageNumber) {
    final clamped = Mushaf.clampPage(pageNumber);
    final index = _pageIndexByNumber[clamped];
    if (index != null) return _pages[index];
    // The database is missing this row; fall back to a synthesized record so
    // the reader still renders rather than throwing mid-swipe.
    return QuranPage(
      pageNumber: clamped,
      startSurahId: 1,
      startAyahNumber: 1,
      juzNumber: 1,
    );
  }

  @override
  Surah getSurahForPage(int pageNumber) {
    _requireLoaded(_surahs, 'surahs');
    // The last Surah that starts at or before this page. Several short Surahs
    // can share a page, so start pages are non-decreasing rather than strictly
    // increasing — taking the last match picks the one the page opens with.
    return _surahs.lastWhereAtOrBefore(
      (surah) => surah.startPage <= pageNumber,
    );
  }

  @override
  int pageForAyah(int surahId, int ayahNumber) {
    _requireLoaded(_pages, 'pages');
    // Page start positions are strictly increasing in (surah, ayah), so the
    // page holding a verse is the last one starting at or before it.
    final page = _pages.lastWhereAtOrBefore(
      (page) =>
          page.startSurahId < surahId ||
          (page.startSurahId == surahId && page.startAyahNumber <= ayahNumber),
    );
    return Mushaf.clampPage(page.pageNumber);
  }

  @override
  Future<List<Ayah>> searchAyahs(String query, {int limit = 50}) async {
    final needle = ArabicText.normalize(query);
    if (needle.isEmpty) return const [];

    // The await sits inside the ??=, so it only runs the first time.
    final index = _searchIndex ??= await _buildSearchIndex();

    final results = <Ayah>[];
    for (final entry in index) {
      if (entry.normalized.contains(needle)) {
        results.add(entry.ayah);
        if (results.length >= limit) break;
      }
    }
    return results;
  }

  /// Every verse paired with its diacritic-stripped form. The whole Quran is
  /// small enough to hold, and this avoids re-normalising it on every
  /// keystroke.
  Future<List<_IndexedAyah>> _buildSearchIndex() async {
    final ayahs = await _dataSource.getAllAyahs();
    return [
      for (final ayah in ayahs)
        _IndexedAyah(ayah, ArabicText.normalize(ayah.text)),
    ];
  }

  static void _requireLoaded(List<Object?> cache, String what) {
    if (cache.isEmpty) {
      throw StateError(
        'QuranMetadataRepository.load() must complete before reading $what',
      );
    }
  }
}

/// A verse alongside its normalized text, for diacritic-insensitive search.
class _IndexedAyah {
  final Ayah ayah;
  final String normalized;

  const _IndexedAyah(this.ayah, this.normalized);
}

extension _OrderedLookup<T> on List<T> {
  /// A copy sorted ascending by [key].
  List<T> sortedBy(int Function(T item) key) =>
      [...this]..sort((a, b) => key(a).compareTo(key(b)));

  /// The last element for which [isAtOrBefore] holds.
  ///
  /// Assumes the predicate is true for a prefix of the list and false
  /// thereafter, which lets this binary search rather than scan. Falls back to
  /// the first element when it holds for none — the Mushaf always starts at
  /// page 1 / Surah 1, so that is the correct floor.
  T lastWhereAtOrBefore(bool Function(T item) isAtOrBefore) {
    var low = 0;
    var high = length - 1;
    var result = 0;
    while (low <= high) {
      final mid = low + (high - low) ~/ 2;
      if (isAtOrBefore(this[mid])) {
        result = mid;
        low = mid + 1;
      } else {
        high = mid - 1;
      }
    }
    return this[result];
  }
}
