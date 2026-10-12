import 'ayah.dart';
import 'hizb.dart';
import 'jalad.dart';
import 'juz.dart';
import 'maqra.dart';
import 'quran_page.dart';
import 'surah.dart';

/// Provides Quran structural metadata (pages, Surahs, Juz', Maqra', Jalad)
/// from local storage.
///
/// [load] hydrates an in-memory cache from the database once at startup; the
/// synchronous getters below serve the UI from that cache so page-to-page
/// swiping never waits on disk I/O.
abstract class QuranMetadataRepository {
  /// Must complete before any synchronous getter below is called.
  Future<void> load();

  /// All pages in ascending page order.
  List<QuranPage> getPages();

  List<Surah> getSurahs();

  List<Juz> getJuzList();

  /// All 240 Maqra' in Mushaf order.
  List<Maqra> getMaqraList();

  /// All 60 Hizb (Xisbi) in Mushaf order.
  List<Hizb> getHizbList();

  /// The eight Maqra' of one Juz', in Mushaf order.
  ///
  /// Empty for a Juz' number outside 1..30, so callers render a Juz' without
  /// its portions rather than failing.
  List<Maqra> getMaqraForJuz(int juzNumber);

  /// The seven Jalad (bound volumes) in Mushaf order.
  List<Jalad> getJaladList();

  /// The Jalad numbered [number], or null when it is outside 1..7.
  Jalad? getJalad(int number);

  /// The Maqra' containing [pageNumber], or null when none does — which is
  /// the case only for a database without Maqra' rows.
  Maqra? maqraForPage(int pageNumber);

  /// The page record for [pageNumber]. Out-of-range input is clamped.
  QuranPage getPage(int pageNumber);

  /// The Surah that [pageNumber] belongs to.
  Surah getSurahForPage(int pageNumber);

  /// Mushaf page holding a given verse, e.g. Surah 2 ayah 255 -> page 42.
  ///
  /// Out-of-range input is clamped to the nearest valid page.
  int pageForAyah(int surahId, int ayahNumber);

  /// Full-text search over the Quran, ignoring Arabic diacritics so a query
  /// typed without harakat still matches the vocalised text.
  ///
  /// Returns at most [limit] verses in Mushaf order.
  Future<List<Ayah>> searchAyahs(String query, {int limit = 50});

  /// The verse at [surahId]/[ayahNumber], text included — what sharing an
  /// ayah reads from. Out-of-range input returns an [Ayah] with empty text
  /// rather than throwing, the same "degrade, don't crash" contract
  /// [getPage] and [pageForAyah] already keep for a bad position.
  Future<Ayah> getAyah(int surahId, int ayahNumber);

  /// Every verse of [surahId] in ayah order, text included — what Translation
  /// Mode renders the Arabic column from, so a verse still shows its Arabic
  /// with no network. Empty for a Surah number outside 1..114.
  Future<List<Ayah>> getSurahAyahs(int surahId);

  /// The words of [surahId]:[ayahNumber] in recitation order, 1-based list
  /// index lining up with the page server's `WordBbox.wordPosition` — so a
  /// per-word overlay (a word note, the selection toolbar) can address a word
  /// by the same index the page geometry uses. Empty for an out-of-range verse.
  ///
  /// Not a bare whitespace split of the stored ayah text: `quran_text` prefixes
  /// every Surah-opening ayah (bar Surah 9, which has none) with the Basmalah,
  /// and stores standalone Quranic pause/sajdah marks as their own
  /// whitespace-separated tokens — neither is a word the page server counts as
  /// its own box, so both are stripped before the split is returned.
  Future<List<String>> getAyahWords(int surahId, int ayahNumber);
}
