import 'hadith.dart';
import 'hadith_baab.dart';
import 'hadith_book.dart';
import 'hadith_chapter.dart';
import 'hadith_grade_record.dart';
import 'hadith_markup.dart';
import 'hadith_scholarly.dart';

/// Reads the Nine Books from the bundled database — see `HadithDatabase`
/// and `tool/build_hadith_db_books9.py`. Books and chapters are cheap enough (9 books,
/// low thousands of chapters total) to load eagerly at startup; hadith lists
/// and search are queried lazily per screen, since the underlying corpus is
/// ~62,000 rows of Arabic and English text.
abstract class HadithRepository {
  /// The Nine Books, in Kutub al-Tis'ah order.
  Future<List<HadithBook>> getBooks();

  /// [bookId]'s chapters, in sunnah.com's page order (an introduction
  /// first, a split Kitab such as Nasa'i 35b right after 35).
  Future<List<HadithChapter>> getChapters(int bookId);

  /// [chapterId]'s Baabs, in sunnah.com's page order — empty for a Kitab
  /// sunnah.com gives no Baab headings.
  Future<List<HadithBaab>> getBaabs(int chapterId);

  /// [chapterId]'s hadiths, in the order sunnah.com itself lists them.
  Future<List<Hadith>> getHadiths(int chapterId);

  /// Every hadith of [bookId], across all its chapters, in reading order —
  /// what the detail reader swipes through so finishing one chapter flows
  /// straight into the next.
  Future<List<Hadith>> getHadithsForBook(int bookId);

  Future<Hadith?> getHadith(int id);

  /// The "Today's Reminder" hadith for [dayIndex] — one of the short
  /// hadiths whose matn was split from its sanad, from [bookId] when given
  /// or any book otherwise, picked as [dayIndex] modulo how many there are,
  /// so any index maps to one. Null only when that pool is empty.
  Future<Hadith?> getDailyHadith(int dayIndex, {int? bookId});

  /// The hadiths whose row ids are in [ids], by id; unknown ids are absent.
  Future<Map<int, Hadith>> getHadithsByIds(Iterable<int> ids);

  /// The hadiths whose [Hadith.hadithKey] is in [keys], by key; unknown keys
  /// are absent.
  Future<Map<String, Hadith>> getHadithsByKeys(Iterable<String> keys);

  /// Which numbering [Hadith.id] is in (`hadith_meta.id_epoch`), or null for
  /// a database that predates it. User data saved with a bare id is only
  /// trusted while this is [HadithRepository.legacyIdEpoch].
  Future<int?> getIdEpoch();

  /// The numbering every release before `hadith_key` existed shipped.
  static const int legacyIdEpoch = 1;

  /// [hadith]'s gradings, one per grader, exactly as stored — empty when
  /// the data records none. Never inferred.
  Future<List<HadithGradeRecord>> getGrades(Hadith hadith);

  /// Other recorded narrations of [hadith] — sunnah.com's own lettered
  /// variants (e.g. Sahih Muslim 8a/8b/8c, grouped under hadith number 8)
  /// in its *chapter*, excluding itself, each row once. These are the only
  /// hadith-to-hadith links `assets/hadith.db` records: it has no cross-book
  /// "this hadith also appears in..." index (that apparatus was never
  /// scraped), so nothing outside [hadith]'s own chapter is ever returned.
  /// Empty when [hadith] has no such variants.
  ///
  /// A shared chapter and number is necessary but not sufficient — see
  /// `areLetteredVariants` for the unrelated same-number pairs the bundled
  /// data holds (Sunan Ibn Majah 1928) and why the reference's letter is
  /// what decides.
  ///
  /// Scoped to the chapter, not the whole book: `hadith_number` is only a
  /// safe grouping key *within* a chapter. Muwatta Malik resets its own
  /// numbering at each of its ~61 chapters (book-wide, "hadith_number = 1"
  /// matches 33 unrelated hadiths), and Sahih Muslim's deliberately
  /// repeated narrations under several topical chapters (715a-z) stay
  /// unlinked across chapters — missing a few genuine siblings is the safe
  /// side of asserting two unrelated hadiths are "related".
  Future<List<Hadith>> getRelatedNarrations(Hadith hadith);

  /// [hadith]'s narrator chain in chain order — `hadith_chain`, the
  /// narrators its own text marks. Empty when it names none.
  Future<List<HadithChainLink>> getChain(Hadith hadith);

  /// Narrator [narratorId]'s profile, or null when there is none.
  Future<NarratorProfile?> getNarrator(int narratorId);

  /// What the critics said of narrator [narratorId].
  Future<List<NarratorCriticOpinion>> getCriticOpinions(int narratorId);

  /// The narrations of the Nine Books the edition's takhrij links with
  /// [hadith], each once, classed by Companion — see [RelatedNarrationKind].
  Future<List<RelatedNarration>> getRelatedHadiths(Hadith hadith);

  /// Where [hadith]'s isnad, matn and marked words are — see
  /// [HadithMarkup]. Null when the data has no markup for it.
  Future<HadithMarkup?> getMarkup(Hadith hadith);

  /// The commentary (شرح) the edition prints under [hadith], or null.
  Future<String?> getSharh(Hadith hadith);

  /// The meaning of rare word [gharibId] — see [HadithSpanKind.gharib].
  Future<String?> getGharibMeaning(int gharibId);

  /// The edition's footnote [footnoteId] — see [HadithSpanKind.footnote].
  Future<String?> getFootnote(int footnoteId);

  /// Hadiths whose Arabic or English text matches [query] — a plain
  /// substring match against text normalized the same way
  /// `ArabicText.normalize` normalizes Quran search queries, so a query
  /// typed without vocalization still matches fully-vocalized Arabic text.
  Future<List<Hadith>> search(String query, {int limit = 50});

  /// Hadiths whose displayed number — [Hadith.hadithNumber], the number the
  /// reading page and the search result both show — is [number].
  ///
  /// Usually one hit per book at most, but not always: sunnah.com groups a
  /// narration repeated verbatim under a single number rather than minting a
  /// new one (Sahih Muslim's 421a/421b/421c all answer to 421), and a few
  /// collections restart their own numbering at each chapter (Muwatta Malik
  /// most visibly) — see [getRelatedNarrations]. Results are ordered by
  /// book, then reading order, and the caller labels each with its book so a
  /// search spanning more than one hit stays readable. Every one of them
  /// opens on the number that was searched.
  Future<List<Hadith>> searchByNumber(int number, {int limit = 50});

  /// Hadiths whose narrator matches [query] — the English narrator line or
  /// the Arabic chain (sanad), normalized the same way as [search].
  Future<List<Hadith>> searchNarrators(String query, {int limit = 50});

  /// Baabs whose Arabic or English title matches [query], normalized the
  /// same way as [search]. Heading-only Baabs (no hadith under them) are
  /// left out — there is nothing to open.
  Future<List<HadithBaabMatch>> searchBaabs(String query, {int limit = 50});
}
