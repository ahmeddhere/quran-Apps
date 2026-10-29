import '../../../core/constants/mushaf.dart';
import '../../../core/utils/arabic_text.dart';
import '../domain/ayah.dart';
import '../domain/hizb.dart';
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
  List<Hizb> _hizbList = const [];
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

  /// Every ayah by (Surah, ayah number), for the lookups that only want one
  /// verse. Read from the database once and shared by every caller.
  Map<(int, int), Ayah>? _ayahByKey;

  /// The read in flight, so callers that arrive together share it instead of
  /// each starting their own. `??=` on the cached value alone is not enough:
  /// it is only assigned after the `await`, so every caller that comes in
  /// before then still sees null and rebuilds the whole Quran. The Parts tab
  /// asks for dozens of ayahs in its first frame.
  Future<Map<(int, int), Ayah>>? _ayahByKeyLoad;
  Future<List<_IndexedAyah>>? _searchIndexBuild;

  Future<Map<(int, int), Ayah>> _ayahMap() async {
    final ready = _ayahByKey;
    if (ready != null) return ready;
    return _ayahByKey = await (_ayahByKeyLoad ??= _loadAyahMap());
  }

  Future<Map<(int, int), Ayah>> _loadAyahMap() async {
    final ayahs = await _dataSource.getAllAyahs();
    return {for (final ayah in ayahs) (ayah.surahId, ayah.ayahNumber): ayah};
  }

  Future<List<_IndexedAyah>> _index() async {
    final ready = _searchIndex;
    if (ready != null) return ready;
    return _searchIndex = await (_searchIndexBuild ??= _buildSearchIndex());
  }

  @override
  Future<void> load() async {
    final pages = await _dataSource.getPages();
    final surahs = await _dataSource.getSurahs();
    final juzList = await _dataSource.getJuzList();
    final maqraList = await _dataSource.getMaqraList();
    final hizbList = await _dataSource.getHizbList();
    final jaladList = await _dataSource.getJaladList();

    // Defensive: guarantee ascending order regardless of what the database
    // returns, so page N always renders the Nth page of the Mushaf and the
    // binary searches below stay valid.
    _pages = pages.sortedBy((page) => page.pageNumber);
    _surahs = surahs.sortedBy((surah) => surah.number);
    _juzList = juzList.sortedBy((juz) => juz.number);
    _maqraList = maqraList.sortedBy((maqra) => maqra.number);
    _hizbList = hizbList.sortedBy((hizb) => hizb.number);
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
  List<Hizb> getHizbList() => _hizbList;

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
    final index = await _index();

    final results = <Ayah>[];
    for (final entry in index) {
      if (entry.normalized.contains(needle)) {
        results.add(entry.ayah);
        if (results.length >= limit) break;
      }
    }
    return results;
  }

  @override
  Future<Ayah> getAyah(int surahId, int ayahNumber) async {
    final byKey = _ayahByKey ?? await _ayahMap();
    return byKey[(surahId, ayahNumber)] ??
        Ayah(surahId: surahId, ayahNumber: ayahNumber, text: '');
  }

  @override
  Future<List<Ayah>> getSurahAyahs(int surahId) async {
    final byKey = _ayahByKey ?? await _ayahMap();
    return [
      for (final ayah in byKey.values)
        if (ayah.surahId == surahId) ayah,
    ]..sort((a, b) => a.ayahNumber.compareTo(b.ayahNumber));
  }

  /// Standalone Quranic pause marks (waqf signs) and the sajdah marker: stored
  /// as their own whitespace-separated tokens in `quran_text`, but drawn as
  /// annotations rather than counted among a word's box in the server layout.
  static final RegExp _letter = RegExp('[ؠ-ي]');

  /// Short particles `quran_text` stores as their own token, but which the
  /// Mushaf rasm draws fused onto the *following* word as a single glyph/word
  /// box — with or without a leading وَ/فَ — see `getAyahWords`.
  /// The vocative "يَا" ("O ...") and the demonstrative "هَا" ("here — ", as
  /// in "هَا أَنتُمْ") are the two the Mushaf rasm connects this way.
  static const Set<String> _fusesWithNextWord = {
    'يَا',
    'وَيَا',
    'فَيَا',
    'هَا',
    'وَهَا',
    'فَهَا',
  };

  /// "بَعْدَ مَا" ("after ... [that]") — another Mushaf rasm word-pair drawn
  /// joined as one box, but unlike [_fusesWithNextWord] "بَعْدَ" only fuses
  /// with a directly-following "مَا", not with whatever word happens to
  /// follow it.
  static const String _bada = 'بَعْدَ';
  static const String _maa = 'مَا';

  // Two ayahs (72:16, 20:94) still land one word box short after all of the
  // above — each has its own single-occurrence classical rasm ligature (a
  // "mawsul" word not covered by the general rules here) that
  // `test/get_ayah_words_test.dart` pins down and tolerates rather than
  // guessing at a rule from just one example each.

  @override
  Future<List<String>> getAyahWords(int surahId, int ayahNumber) async {
    final ayah = await getAyah(surahId, ayahNumber);
    var words = ayah.text
        .split(RegExp(r'\s+'))
        .where((w) => w.isNotEmpty)
        .toList();

    // Every Surah's first ayah is stored with the Basmalah prepended (Surah 9
    // alone has none) — a typesetting convention the Mushaf does not follow:
    // the Basmalah is drawn as its own decorative header line, not as part of
    // ayah 1's word boxes. Strip its 4 words so positions line up.
    // Surah 1's own first ayah *is* the Basmalah, so it is left untouched.
    // (The prefix is always exactly 4 tokens, though a couple of Surahs — 95,
    // 97 — store it with a different diacritic on the first letter than Surah
    // 1's own copy does, so this strips by count rather than exact text.)
    if (ayahNumber == 1 && surahId != 1 && surahId != 9 && words.length > 4) {
      words = words.sublist(4);
    }

    words = words.where((w) => _letter.hasMatch(w)).toList();

    // A short particle the real Mushaf rasm draws fused onto the *following*
    // word as one glyph/word box — concatenate it onto that word (no gap,
    // matching the rasm) rather than leaving it a position of its own with
    // nothing rendered for it.
    final fused = <String>[];
    for (var i = 0; i < words.length; i++) {
      if (i + 1 < words.length &&
          (_fusesWithNextWord.contains(words[i]) ||
              (words[i] == _bada && words[i + 1] == _maa))) {
        fused.add('${words[i]}${words[i + 1]}');
        i++;
      } else {
        fused.add(words[i]);
      }
    }

    return List.unmodifiable(fused);
  }

  /// Every verse paired with its diacritic-stripped form. The whole Quran is
  /// small enough to hold, and this avoids re-normalising it on every
  /// keystroke.
  Future<List<_IndexedAyah>> _buildSearchIndex() async {
    final ayahs = (await _ayahMap()).values;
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
