import 'hadith_note.dart';

/// Persists the reader's private notes on hadiths, in the app's writable
/// user database — never the bundled, read-only `assets/hadith.db`.
///
/// Every method may throw `AppDatabaseException`; callers surface that
/// rather than let it escape into the widget tree — see `TagRepository`
/// for the same contract.
abstract class HadithNoteRepository {
  /// Every note on [hadithId], oldest first — several may exist, since a
  /// hadith's notes accumulate across separate readings rather than
  /// overwriting each other (unlike `WordNote`'s one-per-word slot).
  Future<List<HadithNote>> getNotesForHadith(int hadithId);

  /// Creates a new note on [hadithId] and returns it, with its assigned id.
  /// [hadithKey] — the hadith's stable `Hadith.hadithKey` — is stored with
  /// it so the note follows the hadith if `assets/hadith.db` renumbers.
  Future<HadithNote> addNote({
    required int hadithId,
    required String text,
    String? hadithKey,
  });

  /// Rewrites the text of the note with this [id]. Returns the updated note.
  Future<HadithNote> updateNote({required int id, required String text});

  /// Removes the note with this [id]. Returns whether one was removed.
  Future<bool> deleteNote(int id);
}
