import 'package:flutter/foundation.dart' show compute;

import '../../../core/utils/arabic_text.dart';
import '../domain/hadith.dart';
import '../domain/hadith_baab.dart';
import '../domain/hadith_book.dart';
import '../domain/hadith_chapter.dart';
import '../domain/hadith_grade_record.dart';
import '../domain/hadith_metadata.dart';
import '../domain/hadith_repository.dart';
import '../domain/hadith_scholarly.dart';
import 'hadith_database_data_source.dart';

/// SQLite-backed [HadithRepository].
///
/// Books/chapters/hadiths are plain queries — see
/// `HadithDatabaseDataSource`. Search builds a normalized in-memory index on
/// first use, then reuses it — the same lazy-`??=` shape
/// `QuranMetadataRepositoryImpl.searchAyahs` already uses for Quran search,
/// scaled up: ~62,000 short-to-medium hadith records is still well within a
/// mobile app's memory budget, and a plain substring scan over normalized
/// text is what correctly matches Arabic words carrying an attached prefix
/// (المذكور inside a search for "مذكور", say) — a prefix-only index (SQLite
/// FTS5's default tokenizer) would miss those.
class HadithRepositoryImpl implements HadithRepository {
  final HadithDatabaseDataSource _dataSource;

  HadithRepositoryImpl(this._dataSource);

  /// Built on first search, then reused — cached as a plain list rather
  /// than a future so a later search awaits nothing at all (a future built
  /// during test setup would never resume inside a widget test's fake async
  /// zone; see `QuranMetadataRepositoryImpl._searchIndex`).
  List<_IndexedHadith>? _searchIndex;

  /// The Baab-title counterpart of [_searchIndex], built on first Baab
  /// search the same way.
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
  Future<Hadith?> getDailyHadith(int dayIndex) =>
      _dataSource.getDailyHadith(dayIndex);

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
  Future<List<HadithChainLink>> getChain(Hadith hadith) async {
    final key = hadith.hadithKey;
    return key == null ? const [] : _dataSource.getChain(key);
  }

  @override
  Future<NarratorProfile?> getNarrator(int narratorId) =>
      _dataSource.getNarrator(narratorId);

  @override
  Future<List<NarratorCriticOpinion>> getCriticOpinions(int narratorId) =>
      _dataSource.getCriticOpinions(narratorId);

  @override
  Future<List<SunnahGrade>> getSunnahGrades(Hadith hadith) async {
    final key = hadith.hadithKey;
    return key == null ? const [] : _dataSource.getSunnahGrades(key);
  }

  @override
  Future<HadithFullText> getHadithText(Hadith hadith) async {
    final key = hadith.hadithKey;
    return key == null ? HadithFullText.none : _dataSource.getHadithText(key);
  }

  @override
  Future<List<RelatedNarration>> getRelatedHadiths(Hadith hadith) async {
    final key = hadith.hadithKey;
    if (key == null) return const [];
    final members = await _dataSource.getClusterMembers(key);
    final variants = await getRelatedNarrations(hadith);
    final memberKeys = {
      for (final m in members) ?m.hadithKey,
      for (final v in variants) ?v.hadithKey,
    };
    final rows = await _dataSource.getHadithsByKeys(memberKeys);
    final companions = await _dataSource.getCompanions({key, ...memberKeys});
    final own = companions[key];

    final seen = <String>{key};
    final result = <RelatedNarration>[];
    void add(Hadith? row, String reference) {
      final rowKey = row?.hadithKey;
      if (rowKey != null && !seen.add(rowKey)) return;
      result.add(
        RelatedNarration(
          hadith: row,
          reference: reference,
          kind: rowKey == null
              ? RelatedNarrationKind.unclassified
              : classifyRelated(own, companions[rowKey]),
        ),
      );
    }

    // sunnah.com's own lettered variants first (Sahih Muslim 8a/8b…), then
    // the clusters' members in sunnah.com's order.
    for (final v in variants) {
      add(v, v.reference);
    }
    for (final m in members) {
      final memberKey = m.hadithKey;
      if (memberKey != null && rows[memberKey] == null) continue;
      add(memberKey == null ? null : rows[memberKey], m.reference);
    }
    return result;
  }

  @override
  Future<List<Hadith>> searchByNumber(int number, {int limit = 50}) =>
      _dataSource.getByNumber(number, limit: limit);

  @override
  Future<List<Hadith>> search(String query, {int limit = 50}) =>
      _searchHadiths(query, limit, (entry) => entry.normalized);

  @override
  Future<List<Hadith>> searchNarrators(String query, {int limit = 50}) =>
      _searchHadiths(query, limit, (entry) => entry.normalizedChain);

  Future<List<Hadith>> _searchHadiths(
    String query,
    int limit,
    String Function(_IndexedHadith) field,
  ) async {
    final needle = ArabicText.normalize(query);
    if (needle.isEmpty) return const [];

    final index = _searchIndex ??= await _buildSearchIndex();

    final results = <Hadith>[];
    for (final entry in index) {
      if (field(entry).contains(needle)) {
        results.add(entry.hadith);
        if (results.length >= limit) break;
      }
    }
    return results;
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

  Future<List<_IndexedHadith>> _buildSearchIndex() async {
    final hadiths = await _dataSource.getAllForSearch();
    // Normalising every hadith twice is seconds of work on a phone — done
    // here on the UI isolate it froze the app on the first search.
    final normalized = await compute(_normalizeForSearch, hadiths);
    return [
      for (var i = 0; i < hadiths.length; i++)
        _IndexedHadith(
          hadith: hadiths[i],
          normalized: normalized[i].$1,
          normalizedChain: normalized[i].$2,
        ),
    ];
  }
}

/// (text, chain) normalised for matching, one pair per hadith in order.
List<(String, String)> _normalizeForSearch(List<Hadith> hadiths) => [
  for (final hadith in hadiths)
    (
      ArabicText.normalize(
        '${hadith.arabicText} ${hadith.translationText ?? ''}',
      ),
      // The English narrator line plus the Arabic chain — the chain
      // where it was split off, else the whole Arabic text, which
      // opens with it (Musnad Ahmad's is never split).
      ArabicText.normalize(
        '${hadith.narrator ?? ''} '
        '${hadith.sanadText ?? hadith.arabicText}',
      ),
    ),
];

class _IndexedHadith {
  final Hadith hadith;
  final String normalized;
  final String normalizedChain;

  const _IndexedHadith({
    required this.hadith,
    required this.normalized,
    required this.normalizedChain,
  });
}

class _IndexedBaab {
  final HadithBaabMatch match;
  final String normalized;

  const _IndexedBaab({required this.match, required this.normalized});
}
