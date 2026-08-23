import '../../quran/domain/quran_metadata_repository.dart';
import '../../quran/domain/surah.dart';
import 'bookmark.dart';

/// Builds the Surah / Ayah / Juz' context for a Mushaf page.
///
/// The one place that knows how a page number becomes a position in the Quran,
/// so the reader's bookmark button, the legacy import and any future caller all
/// record the same thing.
///
/// The Ayah recorded is the verse the *page begins with*, taken from the page's
/// own database row. The pages are scanned images, so there is no finer target
/// on screen to point at than the page itself — the verse it opens with is the
/// exact position the saved page resumes from.
class PageBookmarkFactory {
  const PageBookmarkFactory._();

  static Bookmark create(
    int pageNumber,
    QuranMetadataRepository metadata, {
    DateTime? at,
  }) {
    // Clamps out-of-range input to a real page, so a bad page number can never
    // reach the CHECK constraint on the table.
    final page = metadata.getPage(pageNumber);
    final timestamp = at ?? DateTime.now();

    return Bookmark(
      pageNumber: page.pageNumber,
      surahId: page.startSurahId,
      ayahNumber: page.startAyahNumber,
      juzNumber: page.juzNumber,
      label: surahFor(page.startSurahId, metadata)?.transliteration,
      createdAt: timestamp,
      updatedAt: timestamp,
    );
  }

  /// The Surah with [surahId], or null when the metadata has no such row.
  ///
  /// Surahs are cached in ascending order and the set is complete, so the id
  /// indexes the list directly; the bounds check and the identity check below
  /// keep that shortcut honest against a database that is missing rows.
  static Surah? surahFor(int surahId, QuranMetadataRepository metadata) {
    final surahs = metadata.getSurahs();
    final index = surahId - 1;
    if (index >= 0 &&
        index < surahs.length &&
        surahs[index].number == surahId) {
      return surahs[index];
    }
    for (final surah in surahs) {
      if (surah.number == surahId) return surah;
    }
    return null;
  }
}
