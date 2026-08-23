import 'ayah.dart';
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
}
