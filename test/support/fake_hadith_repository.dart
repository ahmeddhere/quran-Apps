import 'package:quran_app/features/hadith/domain/hadith.dart';
import 'package:quran_app/features/hadith/domain/hadith_baab.dart';
import 'package:quran_app/features/hadith/domain/hadith_book.dart';
import 'package:quran_app/features/hadith/domain/hadith_chapter.dart';
import 'package:quran_app/features/hadith/domain/hadith_grade_record.dart';
import 'package:quran_app/features/hadith/domain/hadith_metadata.dart';
import 'package:quran_app/features/hadith/domain/hadith_repository.dart';
import 'package:quran_app/features/hadith/domain/hadith_scholarly.dart';

/// In-memory [HadithRepository] for widget/provider tests — the same reason
/// [FakeBookmarkRepository] stands in for the sqflite-backed one.
class FakeHadithRepository implements HadithRepository {
  final List<HadithBook> books;
  final List<HadithChapter> chapters;
  final List<HadithBaab> baabs;
  final List<Hadith> hadiths;

  /// The `sunnah_*` data, by hadith key / narrator id.
  final Map<String, List<HadithChainLink>> chains;
  final Map<int, NarratorProfile> narrators;
  final Map<int, List<NarratorCriticOpinion>> criticOpinions;
  final Map<String, List<SunnahGrade>> sunnahGrades;
  final Map<String, List<RelatedNarration>> related;
  final Map<String, HadithFullText> fullTexts;

  FakeHadithRepository({
    this.books = const [],
    this.chapters = const [],
    this.baabs = const [],
    this.hadiths = const [],
    this.chains = const {},
    this.narrators = const {},
    this.criticOpinions = const {},
    this.sunnahGrades = const {},
    this.related = const {},
    this.fullTexts = const {},
  });

  @override
  Future<List<HadithBook>> getBooks() async => books;

  @override
  Future<List<HadithChapter>> getChapters(int bookId) async =>
      chapters.where((c) => c.bookId == bookId).toList();

  @override
  Future<List<HadithBaab>> getBaabs(int chapterId) async =>
      baabs.where((b) => b.chapterId == chapterId).toList();

  @override
  Future<List<Hadith>> getHadiths(int chapterId) async =>
      hadiths.where((h) => h.chapterId == chapterId).toList();

  @override
  Future<List<Hadith>> getHadithsForBook(int bookId) async =>
      hadiths.where((h) => h.bookId == bookId).toList();

  @override
  Future<Hadith?> getHadith(int id) async {
    for (final hadith in hadiths) {
      if (hadith.id == id) return hadith;
    }
    return null;
  }

  @override
  Future<Hadith?> getDailyHadith(int dayIndex) async =>
      hadiths.isEmpty ? null : hadiths[dayIndex % hadiths.length];

  /// What [getIdEpoch] answers — null, like a database that predates it,
  /// unless a test sets it.
  int? idEpoch;

  @override
  Future<Map<int, Hadith>> getHadithsByIds(Iterable<int> ids) async => {
    for (final h in hadiths)
      if (ids.contains(h.id)) h.id: h,
  };

  @override
  Future<Map<String, Hadith>> getHadithsByKeys(Iterable<String> keys) async => {
    for (final h in hadiths)
      if (h.hadithKey case final key? when keys.contains(key)) key: h,
  };

  @override
  Future<int?> getIdEpoch() async => idEpoch;

  /// Built from the stored grade text the same way `tool/hadith_keys.py`
  /// builds `hadith_grades`.
  @override
  Future<List<HadithGradeRecord>> getGrades(Hadith hadith) async {
    final grade = HadithGrade.of(hadith);
    if (grade == null) return const [];
    return [
      HadithGradeRecord(
        hadithId: hadith.id,
        grader: grade.grader,
        grade: grade.verdict,
        detail: null,
        source: 'sunnah.com',
      ),
    ];
  }

  @override
  Future<List<Hadith>> getRelatedNarrations(Hadith hadith) async {
    final seen = <int>{};
    return hadiths
        .where((h) => areLetteredVariants(hadith, h) && seen.add(h.id))
        .toList();
  }

  @override
  Future<List<HadithChainLink>> getChain(Hadith hadith) async =>
      chains[hadith.hadithKey] ?? const [];

  @override
  Future<NarratorProfile?> getNarrator(int narratorId) async =>
      narrators[narratorId];

  @override
  Future<List<NarratorCriticOpinion>> getCriticOpinions(int narratorId) async =>
      criticOpinions[narratorId] ?? const [];

  @override
  Future<List<SunnahGrade>> getSunnahGrades(Hadith hadith) async =>
      sunnahGrades[hadith.hadithKey] ?? const [];

  @override
  Future<List<RelatedNarration>> getRelatedHadiths(Hadith hadith) async =>
      related[hadith.hadithKey] ?? const [];

  @override
  Future<HadithFullText> getHadithText(Hadith hadith) async =>
      fullTexts[hadith.hadithKey] ?? HadithFullText.none;

  @override
  Future<List<Hadith>> searchByNumber(int number, {int limit = 50}) async =>
      hadiths.where((h) => h.hadithNumber == number).take(limit).toList();

  @override
  Future<List<Hadith>> searchNarrators(String query, {int limit = 50}) async {
    final needle = query.trim().toLowerCase();
    if (needle.isEmpty) return const [];
    return hadiths
        .where(
          (h) =>
              (h.narrator ?? '').toLowerCase().contains(needle) ||
              (h.sanadText ?? '').contains(needle),
        )
        .take(limit)
        .toList();
  }

  @override
  Future<List<HadithBaabMatch>> searchBaabs(
    String query, {
    int limit = 50,
  }) async {
    final needle = query.trim();
    if (needle.isEmpty) return const [];
    return [
      for (final baab in baabs)
        if ((baab.titleAr ?? '').contains(needle) &&
            hadiths.any((h) => h.baabId == baab.id))
          HadithBaabMatch(
            baab: baab,
            chapter: chapters.firstWhere((c) => c.id == baab.chapterId),
          ),
    ].take(limit).toList();
  }

  @override
  Future<List<Hadith>> search(String query, {int limit = 50}) async {
    final needle = query.trim().toLowerCase();
    if (needle.isEmpty) return const [];
    final results = <Hadith>[];
    for (final hadith in hadiths) {
      final haystack = '${hadith.arabicText} ${hadith.translationText ?? ''}'
          .toLowerCase();
      if (haystack.contains(needle)) {
        results.add(hadith);
        if (results.length >= limit) break;
      }
    }
    return results;
  }
}
