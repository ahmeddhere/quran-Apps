import '../domain/word_note.dart';
import '../domain/word_note_repository.dart';
import 'word_note_database_data_source.dart';

/// SQLite-backed word-note repository.
///
/// A thin domain face over [WordNoteDatabaseDataSource] — see
/// `TagRepositoryImpl` for the same shape. Timestamping and the one-note-per-
/// word rule are already the data source's job (the latter needs a
/// transaction), so this layer adds nothing on top.
class WordNoteRepositoryImpl implements WordNoteRepository {
  final WordNoteDatabaseDataSource _dataSource;

  const WordNoteRepositoryImpl(this._dataSource);

  @override
  Future<List<WordNote>> getNotesForPage(int pageNumber) =>
      _dataSource.getNotesForPage(pageNumber);

  @override
  Future<List<WordNote>> getAllNotes() => _dataSource.getAllNotes();

  @override
  Future<WordNote?> getNote({
    required int surahNumber,
    required int ayahNumber,
    required int wordIndex,
  }) => _dataSource.getNote(
    surahNumber: surahNumber,
    ayahNumber: ayahNumber,
    wordIndex: wordIndex,
  );

  @override
  Future<WordNote> saveNote({
    required int surahNumber,
    required int ayahNumber,
    required int wordIndex,
    required int pageNumber,
    required String text,
  }) => _dataSource.saveNote(
    surahNumber: surahNumber,
    ayahNumber: ayahNumber,
    wordIndex: wordIndex,
    pageNumber: pageNumber,
    text: text,
  );

  @override
  Future<bool> deleteNote({
    required int surahNumber,
    required int ayahNumber,
    required int wordIndex,
  }) => _dataSource.deleteNote(
    surahNumber: surahNumber,
    ayahNumber: ayahNumber,
    wordIndex: wordIndex,
  );
}
