import '../domain/hadith_note.dart';
import '../domain/hadith_note_repository.dart';
import 'hadith_note_database_data_source.dart';

/// SQLite-backed [HadithNoteRepository] — a thin pass-through to
/// [HadithNoteDatabaseDataSource], the same shape `WordNoteRepositoryImpl`
/// has over `WordNoteDatabaseDataSource`.
class HadithNoteRepositoryImpl implements HadithNoteRepository {
  final HadithNoteDatabaseDataSource _dataSource;

  const HadithNoteRepositoryImpl(this._dataSource);

  @override
  Future<List<HadithNote>> getNotesForHadith(int hadithId) =>
      _dataSource.getNotesForHadith(hadithId);

  @override
  Future<HadithNote> addNote({
    required int hadithId,
    required String text,
    String? hadithKey,
  }) =>
      _dataSource.addNote(hadithId: hadithId, text: text, hadithKey: hadithKey);

  @override
  Future<HadithNote> updateNote({required int id, required String text}) =>
      _dataSource.updateNote(id: id, text: text);

  @override
  Future<bool> deleteNote(int id) => _dataSource.deleteNote(id);
}
