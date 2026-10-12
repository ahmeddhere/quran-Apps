import 'package:sqflite/sqflite.dart';

import '../../../core/database/app_database.dart';
import '../domain/tag.dart';
import 'hadith_tag_table.dart';
import 'tag_table.dart';

/// Reads and writes `hadith_tags` rows in the user database.
///
/// Mirrors the hadith-tag slice of `TagDatabaseDataSource` — same join
/// shape, same insert-then-ignore-then-read idiom for the unique link — just
/// scoped to `hadith_id` instead of surah/ayah.
class HadithTagDatabaseDataSource {
  final Database _db;

  const HadithTagDatabaseDataSource(this._db);

  Future<List<Tag>> getTagsForHadith(int hadithId) async {
    final rows = await _guard(
      'read tags for hadith $hadithId',
      () => _db.rawQuery(
        '''
        SELECT t.${TagTable.columnId} AS ${TagTable.columnId},
               t.${TagTable.columnName} AS ${TagTable.columnName},
               t.${TagTable.columnCreatedAt} AS ${TagTable.columnCreatedAt}
        FROM ${TagTable.name} t
        INNER JOIN ${HadithTagTable.name} ht
          ON ht.${HadithTagTable.columnTagId} = t.${TagTable.columnId}
        WHERE ht.${HadithTagTable.columnHadithId} = ?
        ORDER BY ${TagTable.orderByName}
        ''',
        [hadithId],
      ),
    );
    return rows.map(_tagFromRow).toList(growable: false);
  }

  /// Links the hadith to the tag, or leaves the existing link unchanged —
  /// same idiom `TagDatabaseDataSource.tagAyah` uses for its own unique
  /// constraint.
  Future<void> tagHadith({
    required int tagId,
    required int hadithId,
    String? hadithKey,
  }) {
    return _guard('tag hadith $hadithId with tag $tagId', () async {
      await _db.insert(HadithTagTable.name, {
        HadithTagTable.columnTagId: tagId,
        HadithTagTable.columnHadithId: hadithId,
        HadithTagTable.columnHadithKey: hadithKey,
        HadithTagTable.columnCreatedAt: DateTime.now().millisecondsSinceEpoch,
      }, conflictAlgorithm: ConflictAlgorithm.ignore);
    });
  }

  Future<bool> untagHadith({required int tagId, required int hadithId}) async {
    final removed = await _guard(
      'untag hadith $hadithId from tag $tagId',
      () => _db.delete(
        HadithTagTable.name,
        where:
            '${HadithTagTable.columnTagId} = ? AND '
            '${HadithTagTable.columnHadithId} = ?',
        whereArgs: [tagId, hadithId],
      ),
    );
    return removed > 0;
  }

  static Tag _tagFromRow(Map<String, Object?> row) => Tag(
    id: row[TagTable.columnId] as int?,
    name: row[TagTable.columnName] as String,
    createdAt: DateTime.fromMillisecondsSinceEpoch(
      row[TagTable.columnCreatedAt] as int,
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
