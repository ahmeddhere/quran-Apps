import 'tag.dart';

/// Persists a reader's hadith-tag links, in the app's writable user database.
///
/// Reuses the same [Tag] catalog `TagRepository` manages (one tag pool
/// shared between ayahs and hadiths) — this repository only owns the
/// hadith side of the many-to-many link, the same split `TagRepository`
/// itself has between the flat tag list and `AyahTag` membership.
///
/// Every method may throw `AppDatabaseException`; callers surface that
/// rather than let it escape into the widget tree — see `TagRepository`
/// for the same contract.
abstract class HadithTagRepository {
  /// Every tag the hadith with this id currently carries.
  Future<List<Tag>> getTagsForHadith(int hadithId);

  /// Links the hadith to the tag, or does nothing if it is linked already.
  /// [hadithKey] — the hadith's stable `Hadith.hadithKey` — is stored with
  /// the link so it follows the hadith if `assets/hadith.db` renumbers.
  Future<void> tagHadith({
    required int tagId,
    required int hadithId,
    String? hadithKey,
  });

  /// Removes the link between the hadith and the tag, if any. Returns
  /// whether one was removed.
  Future<bool> untagHadith({required int tagId, required int hadithId});
}
