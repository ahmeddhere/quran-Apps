import 'package:sqflite/sqflite.dart';

import '../../../core/database/app_database.dart';
import '../domain/hadith_note.dart';
import 'hadith_note_table.dart';

/// Reads and writes `hadith_notes` rows in the user database.
///
/// Mirrors `WordNoteDatabaseDataSource`'s shape, but plain multi-row CRUD
/// by primary key rather than an upsert-by-natural-key: a hadith can carry
/// several independent notes, so there's no "the" row to update in place.
/// Every method translates sqflite's [DatabaseException] into
/// [AppDatabaseException] so nothing storage-shaped escapes past here.
class HadithNoteDatabaseDataSource {
  final Database _db;

  const HadithNoteDatabaseDataSource(this._db);

  Future<List<HadithNote>> getNotesForHadith(int hadithId) async {
    final rows = await _guard(
      'read notes for hadith $hadithId',
      () => _db.query(
        HadithNoteTable.name,
        where: '${HadithNoteTable.columnHadithId} = ?',
        whereArgs: [hadithId],
        orderBy: '${HadithNoteTable.columnCreatedAt} ASC',
      ),
    );
    return rows.map(_fromRow).toList(growable: false);
  }

  Future<HadithNote> addNote({
    required int hadithId,
    required String text,
    String? hadithKey,
  }) async {
    final trimmed = text.trim();
    final nowMs = DateTime.now().millisecondsSinceEpoch;

    return _guard('add note for hadith $hadithId', () async {
      final id = await _db.insert(HadithNoteTable.name, {
        HadithNoteTable.columnHadithId: hadithId,
        HadithNoteTable.columnHadithKey: hadithKey,
        HadithNoteTable.columnText: trimmed,
        HadithNoteTable.columnCreatedAt: nowMs,
        HadithNoteTable.columnUpdatedAt: nowMs,
      });
      return HadithNote(
        id: id,
        hadithId: hadithId,
        text: trimmed,
        createdAt: DateTime.fromMillisecondsSinceEpoch(nowMs),
        updatedAt: DateTime.fromMillisecondsSinceEpoch(nowMs),
      );
    });
  }

  Future<HadithNote> updateNote({required int id, required String text}) async {
    final trimmed = text.trim();
    final nowMs = DateTime.now().millisecondsSinceEpoch;

    return _guard('update note $id', () async {
      await _db.update(
        HadithNoteTable.name,
        {
          HadithNoteTable.columnText: trimmed,
          HadithNoteTable.columnUpdatedAt: nowMs,
        },
        where: '${HadithNoteTable.columnId} = ?',
        whereArgs: [id],
      );
      final rows = await _db.query(
        HadithNoteTable.name,
        where: '${HadithNoteTable.columnId} = ?',
        whereArgs: [id],
        limit: 1,
      );
      if (rows.isEmpty) {
        throw AppDatabaseException('note $id no longer exists');
      }
      return _fromRow(rows.first);
    });
  }

  Future<bool> deleteNote(int id) async {
    final removed = await _guard(
      'delete note $id',
      () => _db.delete(
        HadithNoteTable.name,
        where: '${HadithNoteTable.columnId} = ?',
        whereArgs: [id],
      ),
    );
    return removed > 0;
  }

  static HadithNote _fromRow(Map<String, Object?> row) => HadithNote(
    id: row[HadithNoteTable.columnId] as int?,
    hadithId: row[HadithNoteTable.columnHadithId] as int,
    text: row[HadithNoteTable.columnText] as String,
    createdAt: DateTime.fromMillisecondsSinceEpoch(
      row[HadithNoteTable.columnCreatedAt] as int,
    ),
    updatedAt: DateTime.fromMillisecondsSinceEpoch(
      row[HadithNoteTable.columnUpdatedAt] as int,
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
