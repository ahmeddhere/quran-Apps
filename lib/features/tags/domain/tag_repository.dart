import 'ayah_tag.dart';
import 'tag.dart';

/// Persists tags and their ayah links across app sessions.
///
/// Every method may throw [AppDatabaseException]; callers are expected to
/// surface that rather than let it escape into the widget tree — see
/// `BookmarkRepository` for the same contract.
abstract class TagRepository {
  /// Every tag, alphabetical by name.
  Future<List<Tag>> getTags();

  /// The tag named [name], reusing the existing row case-insensitively rather
  /// than creating a second one — this is what "no duplicate tags" means in
  /// practice: creating "tijabo" twice returns the same tag both times.
  Future<Tag> getOrCreateTag(String name);

  /// Deletes [tagId] and, through the table's own `ON DELETE CASCADE`, every
  /// ayah it was linked to. Returns whether a tag was actually removed.
  Future<bool> deleteTag(int tagId);

  /// Every tag the ayah at [surahId]/[ayahNumber] currently carries.
  Future<List<Tag>> getTagsForAyah(int surahId, int ayahNumber);

  /// Every ayah filed under [tagId], ordered by Mushaf page 1 → 604 (page 1
  /// first, page 604 last), with surah, ayah and insertion order breaking
  /// ties on the same page.
  Future<List<AyahTag>> getAyahsForTag(int tagId);

  /// Every ayah-tag link on [pageNumber] — one row per tag an ayah on that
  /// page carries, so an ayah tagged twice appears twice. Callers that only
  /// care *whether* an ayah is tagged (see `AyahHighlightLayer`'s persistent
  /// tag highlight) collapse this into a set of ayahs themselves.
  Future<List<AyahTag>> getTaggedAyahsForPage(int pageNumber);

  /// Links the ayah to the tag, or does nothing if it is linked already.
  /// Returns the stored link either way.
  Future<AyahTag> tagAyah({
    required int tagId,
    required int surahId,
    required int ayahNumber,
    required int pageNumber,
  });

  /// Removes the link between the ayah and the tag, if any. Returns whether
  /// one was removed.
  Future<bool> untagAyah({
    required int tagId,
    required int surahId,
    required int ayahNumber,
  });
}
