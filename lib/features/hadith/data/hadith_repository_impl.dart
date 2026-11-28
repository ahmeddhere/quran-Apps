import '../../../core/utils/arabic_text.dart';
import '../domain/hadith.dart';
import '../domain/hadith_baab.dart';
import '../domain/hadith_book.dart';
import '../domain/hadith_chapter.dart';
import '../domain/hadith_grade_record.dart';
import '../domain/hadith_markup.dart';
import '../domain/hadith_metadata.dart';
import '../domain/hadith_repository.dart';
import '../domain/hadith_scholarly.dart';
import 'hadith_database_data_source.dart';

/// SQLite-backed [HadithRepository].
///
/// Books/chapters/hadiths are plain queries — see
/// `HadithDatabaseDataSource`. Hadith search is a substring scan, in SQLite,
/// over text the build already normalized (`hadith_search`, see
/// `tool/build_hadith_db_books9.py`) — what correctly matches Arabic words
/// carrying an attached prefix (المذكور inside a search for "مذكور", say),
/// which a prefix-only index (SQLite FTS5's default tokenizer) would miss,
/// without normalizing ~62,500 vocalized texts on the phone first.
class HadithRepositoryImpl implements HadithRepository {
  final HadithDatabaseDataSource _dataSource;

  HadithRepositoryImpl(this._dataSource);

  /// Every Baab title, normalized, built on first Baab search then reused —
  /// cached as a plain list rather than a future so a later search awaits
  /// nothing at all (a future built during test setup would never resume
  /// inside a widget test's fake async zone; see
  /// `QuranMetadataRepositoryImpl._searchIndex`).
  List<_IndexedBaab>? _baabIndex;

  @override
  Future<List<HadithBook>> getBooks() => _dataSource.getBooks();

  @override
  Future<List<HadithChapter>> getChapters(int bookId) =>
      _dataSource.getChapters(bookId);

  @override
  Future<List<HadithBaab>> getBaabs(int chapterId) async =>
      HadithBaab.withContinuations(await _dataSource.getBaabs(chapterId));

  @override
  Future<List<Hadith>> getHadiths(int chapterId) =>
      _dataSource.getHadiths(chapterId);

  @override
  Future<List<Hadith>> getHadithsForBook(int bookId) =>
      _dataSource.getHadithsForBook(bookId);

  @override
  Future<Hadith?> getHadith(int id) => _dataSource.getHadith(id);

  @override
  Future<Map<int, Hadith>> getHadithsByIds(Iterable<int> ids) =>
      _dataSource.getHadithsByIds(ids);

  @override
  Future<Map<String, Hadith>> getHadithsByKeys(Iterable<String> keys) =>
      _dataSource.getHadithsByKeys(keys);

  @override
  Future<Hadith?> getDailyHadith(int dayIndex, {int? bookId}) =>
      _dataSource.getDailyHadith(dayIndex, bookId: bookId);

  @override
  Future<int?> getIdEpoch() => _dataSource.getIdEpoch();

  @override
  Future<List<HadithGradeRecord>> getGrades(Hadith hadith) =>
      _dataSource.getGrades(hadith.id);

  @override
  Future<List<Hadith>> getRelatedNarrations(Hadith hadith) async {
    final number = hadith.hadithNumber;
    if (number == null) return const [];
    final candidates = await _dataSource.getRelatedNarrations(
      hadith.chapterId,
      number,
      hadith.id,
    );
    // The query only narrows to same chapter + number; whether that makes
    // them variants is the reference's letter to say — see
    // `areLetteredVariants`. Deduplicated by row id, the one unique key.
    final seen = <int>{};
    return [
      for (final candidate in candidates)
        if (areLetteredVariants(hadith, candidate) && seen.add(candidate.id))
          candidate,
    ];
  }

  @override
  Future<List<HadithChainLink>> getChain(Hadith hadith) =>
      _dataSource.getChain(hadith.id);

  @override
  Future<NarratorProfile?> getNarrator(int narratorId) =>
      _dataSource.getNarrator(narratorId);

  @override
  Future<List<NarratorCriticOpinion>> getCriticOpinions(int narratorId) =>
      _dataSource.getCriticOpinions(narratorId);

  @override
  Future<List<RelatedNarration>> getRelatedHadiths(Hadith hadith) async => [
    for (final (:hadith, :kind) in await _dataSource.getRelated(hadith.id))
      RelatedNarration(
        hadith: hadith,
        reference: hadith.reference,
        kind: switch (kind) {
          1 => RelatedNarrationKind.mutabaah,
          2 => RelatedNarrationKind.shahid,
          _ => RelatedNarrationKind.unclassified,
        },
      ),
  ];

  @override
  Future<HadithMarkup?> getMarkup(Hadith hadith) async => HadithMarkup.parse(
    hadith.arabicText,
    await _dataSource.getMarkup(hadith.id),
  );

  @override
  Future<String?> getSharh(Hadith hadith) => _dataSource.getSharh(hadith.id);

  @override
  Future<String?> getGharibMeaning(int gharibId) =>
      _dataSource.getGharibMeaning(gharibId);

  @override
  Future<String?> getFootnote(int footnoteId) =>
      _dataSource.getFootnote(footnoteId);

  @override
  Future<List<Hadith>> searchByNumber(int number, {int limit = 50}) =>
      _dataSource.getByNumber(number, limit: limit);

  @override
  Future<List<Hadith>> search(String query, {int limit = 50}) =>
      _searchHadiths(query, limit, 'text');

  @override
  Future<List<Hadith>> searchNarrators(String query, {int limit = 50}) =>
      _searchHadiths(query, limit, 'chain');

  Future<List<Hadith>> _searchHadiths(
    String query,
    int limit,
    String column,
  ) async {
    final needle = ArabicText.normalize(query);
    if (needle.isEmpty) return const [];
    return _dataSource.searchNormalized(needle, column: column, limit: limit);
  }

  @override
  Future<List<HadithBaabMatch>> searchBaabs(
    String query, {
    int limit = 50,
  }) async {
    final needle = ArabicText.normalize(query);
    if (needle.isEmpty) return const [];

    final index = _baabIndex ??= (await _dataSource.getBaabMatchesForSearch())
        .map(
          (match) => _IndexedBaab(
            match: match,
            normalized: ArabicText.normalize(
              '${match.baab.titleAr ?? ''} ${match.baab.titleEn ?? ''}',
            ),
          ),
        )
        .toList(growable: false);

    final results = <HadithBaabMatch>[];
    for (final entry in index) {
      if (entry.normalized.contains(needle)) {
        results.add(entry.match);
        if (results.length >= limit) break;
      }
    }
    return results;
  }
}

class _IndexedBaab {
  final HadithBaabMatch match;
  final String normalized;

  const _IndexedBaab({required this.match, required this.normalized});
}
