import 'package:sqflite/sqflite.dart';

import '../../../core/constants/mushaf.dart';
import '../../../core/database/app_database.dart';
import '../domain/ayah_tag.dart';
import '../domain/tag.dart';
import 'ayah_tag_table.dart';
import 'tag_table.dart';

/// Reads and writes `tags` and `ayah_tags` rows in the user database.
///
/// One data source over both tables, rather than one each: every query here
/// but the plain tag list either joins them or is meaningless without the
/// other, so splitting them would only move a join out of SQL and into Dart.
/// Mirrors `BookmarkDatabaseDataSource` otherwise — this layer knows SQL and
/// column names, `TagRepositoryImpl` knows the domain.
class TagDatabaseDataSource {
  final Database _db;

  const TagDatabaseDataSource(this._db);

  Future<List<Tag>> getAllTags() async {
    final rows = await _guard(
      'read tags',
      () => _db.query(TagTable.name, orderBy: TagTable.orderByName),
    );
    return rows.map(_tagFromRow).toList(growable: false);
  }

  /// Returns the tag named [name], reusing the row that already carries it
  /// (case-insensitively, via the column's own `COLLATE NOCASE`) rather than
  /// inserting a second one.
  Future<Tag> getOrCreateTag(String name) {
    final trimmed = name.trim();
    return _guard('save tag "$trimmed"', () {
      return _db.transaction((txn) async {
        final existing = await txn.query(
          TagTable.name,
          where: '${TagTable.columnName} = ?',
          whereArgs: [trimmed],
          limit: 1,
        );
        if (existing.isNotEmpty) return _tagFromRow(existing.first);

        final createdAtMs = DateTime.now().millisecondsSinceEpoch;
        final id = await txn.insert(TagTable.name, {
          TagTable.columnName: trimmed,
          TagTable.columnCreatedAt: createdAtMs,
        });
        return Tag(
          id: id,
          name: trimmed,
          createdAt: DateTime.fromMillisecondsSinceEpoch(createdAtMs),
        );
      });
    });
  }

  /// Number of tags removed — 0 when [tagId] did not exist. `ON DELETE
  /// CASCADE` on `ayah_tags.tag_id` removes its links in the same statement.
  Future<int> deleteTag(int tagId) {
    return _guard(
      'delete tag $tagId',
      () => _db.delete(
        TagTable.name,
        where: '${TagTable.columnId} = ?',
        whereArgs: [tagId],
      ),
    );
  }

  Future<List<Tag>> getTagsForAyah(int surahId, int ayahNumber) async {
    final rows = await _guard(
      'read tags for surah $surahId ayah $ayahNumber',
      () => _db.rawQuery(
        '''
        SELECT t.${TagTable.columnId} AS ${TagTable.columnId},
               t.${TagTable.columnName} AS ${TagTable.columnName},
               t.${TagTable.columnCreatedAt} AS ${TagTable.columnCreatedAt}
        FROM ${TagTable.name} t
        INNER JOIN ${AyahTagTable.name} at
          ON at.${AyahTagTable.columnTagId} = t.${TagTable.columnId}
        WHERE at.${AyahTagTable.columnSurahId} = ?
          AND at.${AyahTagTable.columnAyahNumber} = ?
        ORDER BY ${TagTable.orderByName}
        ''',
        [surahId, ayahNumber],
      ),
    );
    return rows.map(_tagFromRow).toList(growable: false);
  }

  Future<List<AyahTag>> getAyahsForTag(int tagId) async {
    final rows = await _guard(
      'read ayahs for tag $tagId',
      () => _db.query(
        AyahTagTable.name,
        where: '${AyahTagTable.columnTagId} = ?',
        whereArgs: [tagId],
        orderBy: AyahTagTable.orderByPage,
      ),
    );
    return rows.map(_ayahTagFromRow).toList(growable: false);
  }

  Future<List<AyahTag>> getTaggedAyahsForPage(int pageNumber) async {
    final rows = await _guard(
      'read tagged ayahs for page $pageNumber',
      () => _db.query(
        AyahTagTable.name,
        where: '${AyahTagTable.columnPageNumber} = ?',
        whereArgs: [pageNumber],
      ),
    );
    return rows.map(_ayahTagFromRow).toList(growable: false);
  }

  /// Links the ayah to the tag, or returns the existing link unchanged.
  ///
  /// Insert-then-ignore-then-re-read, the same idiom `BookmarkDatabaseDataSource
  /// .upsert` uses for its own unique constraint: portable across the SQLite
  /// versions Android ships, and it leaves an existing row's `createdAt`
  /// alone rather than resetting it.
  Future<AyahTag> tagAyah({
    required int tagId,
    required int surahId,
    required int ayahNumber,
    required int pageNumber,
  }) async {
    final page = Mushaf.clampPage(pageNumber);

    return _guard(
      'tag surah $surahId ayah $ayahNumber with tag $tagId',
      () async {
        await _db.insert(AyahTagTable.name, {
          AyahTagTable.columnTagId: tagId,
          AyahTagTable.columnSurahId: surahId,
          AyahTagTable.columnAyahNumber: ayahNumber,
          AyahTagTable.columnPageNumber: page,
          AyahTagTable.columnCreatedAt: DateTime.now().millisecondsSinceEpoch,
        }, conflictAlgorithm: ConflictAlgorithm.ignore);

        final rows = await _db.query(
          AyahTagTable.name,
          where:
              '${AyahTagTable.columnTagId} = ? AND '
              '${AyahTagTable.columnSurahId} = ? AND '
              '${AyahTagTable.columnAyahNumber} = ?',
          whereArgs: [tagId, surahId, ayahNumber],
          limit: 1,
        );
        return _ayahTagFromRow(rows.first);
      },
    );
  }

  Future<bool> untagAyah({
    required int tagId,
    required int surahId,
    required int ayahNumber,
  }) async {
    final removed = await _guard(
      'untag surah $surahId ayah $ayahNumber from tag $tagId',
      () => _db.delete(
        AyahTagTable.name,
        where:
            '${AyahTagTable.columnTagId} = ? AND '
            '${AyahTagTable.columnSurahId} = ? AND '
            '${AyahTagTable.columnAyahNumber} = ?',
        whereArgs: [tagId, surahId, ayahNumber],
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

  static AyahTag _ayahTagFromRow(Map<String, Object?> row) => AyahTag(
    id: row[AyahTagTable.columnId] as int?,
    tagId: row[AyahTagTable.columnTagId] as int,
    surahId: row[AyahTagTable.columnSurahId] as int,
    ayahNumber: row[AyahTagTable.columnAyahNumber] as int,
    pageNumber: row[AyahTagTable.columnPageNumber] as int,
    createdAt: DateTime.fromMillisecondsSinceEpoch(
      row[AyahTagTable.columnCreatedAt] as int,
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
