import 'word_note.dart';

/// Persists the reader's per-word notes across app sessions.
///
/// Every method may throw [AppDatabaseException]; callers surface that rather
/// than let it escape into the widget tree — see `TagRepository` for the same
/// contract.
abstract class WordNoteRepository {
  /// Every note pinned to a word on [pageNumber], in no particular order —
  /// the reader's overlay positions each one from its own word box. One row
  /// per word, since a word carries at most one note.
  Future<List<WordNote>> getNotesForPage(int pageNumber);

  /// Every note the reader has ever saved, most recently updated first — what
  /// the Index sheet's Notes tab lists.
  Future<List<WordNote>> getAllNotes();

  /// The note on the word at [surahNumber]/[ayahNumber]/[wordIndex], or null
  /// if it carries none — what the input dialog pre-fills from when the
  /// reader holds a word again.
  Future<WordNote?> getNote({
    required int surahNumber,
    required int ayahNumber,
    required int wordIndex,
  });

  /// Writes [text] to the word's note, creating the row or replacing the text
  /// of the one already there. Returns the stored note. The original
  /// `createdAt` is kept on an update.
  Future<WordNote> saveNote({
    required int surahNumber,
    required int ayahNumber,
    required int wordIndex,
    required int pageNumber,
    required String text,
  });

  /// Removes the word's note, if any. Returns whether one was removed.
  Future<bool> deleteNote({
    required int surahNumber,
    required int ayahNumber,
    required int wordIndex,
  });
}
