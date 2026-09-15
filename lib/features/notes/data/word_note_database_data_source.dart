import 'package:sqflite/sqflite.dart';

import '../../../core/constants/mushaf.dart';
import '../../../core/database/app_database.dart';
import '../domain/word_note.dart';
import 'word_note_table.dart';

/// Reads and writes `word_notes` rows in the user database.
///
/// Mirrors `TagDatabaseDataSource`: this layer knows SQL and column names, the
/// repository above it knows the domain. Every method translates sqflite's
/// [DatabaseException] into [AppDatabaseException] so nothing storage-shaped
/// escapes past here.
class WordNoteDatabaseDataSource {
  final Database _db;

  const WordNoteDatabaseDataSource(this._db);

  Future<List<WordNote>> getNotesForPage(int pageNumber) async {
    final rows = await _guard(
      'read notes for page $pageNumber',
      () => _db.query(
        WordNoteTable.name,
        where: '${WordNoteTable.columnPageNumber} = ?',
        whereArgs: [Mushaf.clampPage(pageNumber)],
      ),
    );
    return rows.map(_fromRow).toList(growable: false);
  }

  Future<List<WordNote>> getAllNotes() async {
    final rows = await _guard(
      'read all notes',
      () => _db.query(
        WordNoteTable.name,
        orderBy: '${WordNoteTable.columnUpdatedAt} DESC',
      ),
    );
    return rows.map(_fromRow).toList(growable: false);
  }

  Future<WordNote?> getNote({
    required int surahNumber,
    required int ayahNumber,
    required int wordIndex,
  }) async {
    final rows = await _guard(
      'read note for $surahNumber:$ayahNumber word $wordIndex',
      () => _db.query(
        WordNoteTable.name,
        where:
            '${WordNoteTable.columnSurahNumber} = ? AND '
            '${WordNoteTable.columnAyahNumber} = ? AND '
            '${WordNoteTable.columnWordIndex} = ?',
        whereArgs: [surahNumber, ayahNumber, wordIndex],
        limit: 1,
      ),
    );
    return rows.isEmpty ? null : _fromRow(rows.first);
  }

  /// Inserts the note, or refreshes the text of the one already on that word.
  ///
  /// An update-then-insert inside one transaction rather than an upsert: the
  /// `ON CONFLICT ... DO UPDATE` syntax needs SQLite 3.24, which Android
  /// releases before 11 do not ship. This is portable and, unlike
  /// `ConflictAlgorithm.replace`, it keeps the original row — replace would
  /// delete and re-insert, resetting the id and `createdAt`.
  Future<WordNote> saveNote({
    required int surahNumber,
    required int ayahNumber,
    required int wordIndex,
    required int pageNumber,
    required String text,
  }) async {
    final page = Mushaf.clampPage(pageNumber);
    final trimmed = text.trim();
    final nowMs = DateTime.now().millisecondsSinceEpoch;

    return _guard(
      'save note for $surahNumber:$ayahNumber word $wordIndex',
      () async {
        return _db.transaction((txn) async {
          final updated = await txn.update(
            WordNoteTable.name,
            {
              WordNoteTable.columnText: trimmed,
              WordNoteTable.columnUpdatedAt: nowMs,
              WordNoteTable.columnPageNumber: page,
            },
            where:
                '${WordNoteTable.columnSurahNumber} = ? AND '
                '${WordNoteTable.columnAyahNumber} = ? AND '
                '${WordNoteTable.columnWordIndex} = ?',
            whereArgs: [surahNumber, ayahNumber, wordIndex],
          );

          if (updated == 0) {
            await txn.insert(WordNoteTable.name, {
              WordNoteTable.columnSurahNumber: surahNumber,
              WordNoteTable.columnAyahNumber: ayahNumber,
              WordNoteTable.columnWordIndex: wordIndex,
              WordNoteTable.columnPageNumber: page,
              WordNoteTable.columnText: trimmed,
              WordNoteTable.columnCreatedAt: nowMs,
              WordNoteTable.columnUpdatedAt: nowMs,
            });
          }

          // Re-read rather than assume: an updated row keeps its own id and
          // createdAt, which the caller needs to fold the note back into its
          // on-screen list.
          final rows = await txn.query(
            WordNoteTable.name,
            where:
                '${WordNoteTable.columnSurahNumber} = ? AND '
                '${WordNoteTable.columnAyahNumber} = ? AND '
                '${WordNoteTable.columnWordIndex} = ?',
            whereArgs: [surahNumber, ayahNumber, wordIndex],
            limit: 1,
          );
          return _fromRow(rows.first);
        });
      },
    );
  }

  Future<bool> deleteNote({
    required int surahNumber,
    required int ayahNumber,
    required int wordIndex,
  }) async {
    final removed = await _guard(
      'delete note for $surahNumber:$ayahNumber word $wordIndex',
      () => _db.delete(
        WordNoteTable.name,
        where:
            '${WordNoteTable.columnSurahNumber} = ? AND '
            '${WordNoteTable.columnAyahNumber} = ? AND '
            '${WordNoteTable.columnWordIndex} = ?',
        whereArgs: [surahNumber, ayahNumber, wordIndex],
      ),
    );
    return removed > 0;
  }

  static WordNote _fromRow(Map<String, Object?> row) => WordNote(
    id: row[WordNoteTable.columnId] as int?,
    surahNumber: row[WordNoteTable.columnSurahNumber] as int,
    ayahNumber: row[WordNoteTable.columnAyahNumber] as int,
    wordIndex: row[WordNoteTable.columnWordIndex] as int,
    pageNumber: row[WordNoteTable.columnPageNumber] as int,
    text: row[WordNoteTable.columnText] as String,
    createdAt: DateTime.fromMillisecondsSinceEpoch(
      row[WordNoteTable.columnCreatedAt] as int,
    ),
    updatedAt: DateTime.fromMillisecondsSinceEpoch(
      row[WordNoteTable.columnUpdatedAt] as int,
    ),
  );

  /// Runs [action], re-throwing storage failures as [AppDatabaseException].
  static Future<T> _guard<T>(String what, Future<T> Function() action) async {
    try {
      return await action();
    } on DatabaseException catch (error) {
      throw AppDatabaseException('could not $what', error);
    }
  }
}
