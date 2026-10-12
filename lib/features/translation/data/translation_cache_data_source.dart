import 'package:sqflite/sqflite.dart';

import '../../../core/database/app_database.dart';
import 'translation_cache_table.dart';

/// A cached surah payload and when it was stored.
class CachedSurahPayload {
  final String payload;
  final DateTime fetchedAt;

  const CachedSurahPayload({required this.payload, required this.fetchedAt});
}

/// Reads and writes `translation_suras` rows in the user database.
///
/// Knows SQL and column names; the repository above it knows the domain. Every
/// method funnels sqflite's [DatabaseException] into [AppDatabaseException].
class TranslationCacheDataSource {
  final Database _db;

  const TranslationCacheDataSource(this._db);

  Future<CachedSurahPayload?> getSurah(String edition, int sura) async {
    final rows = await _guard(
      'read cached translation $edition/$sura',
      () => _db.query(
        TranslationCacheTable.name,
        where:
            '${TranslationCacheTable.columnEdition} = ? AND '
            '${TranslationCacheTable.columnSura} = ?',
        whereArgs: [edition, sura],
        limit: 1,
      ),
    );
    if (rows.isEmpty) return null;
    final row = rows.first;
    return CachedSurahPayload(
      payload: row[TranslationCacheTable.columnPayload]! as String,
      fetchedAt: DateTime.fromMillisecondsSinceEpoch(
        row[TranslationCacheTable.columnFetchedAt]! as int,
      ),
    );
  }

  /// Number of cached surahs per edition, for every edition with at least
  /// one row — one grouped query rather than one COUNT per edition, since the
  /// language picker needs this for every edition at once.
  Future<Map<String, int>> countSurasByEdition() async {
    final rows = await _guard(
      'count cached translations',
      () => _db.rawQuery(
        'SELECT ${TranslationCacheTable.columnEdition} AS edition, '
        'COUNT(*) AS n FROM ${TranslationCacheTable.name} '
        'GROUP BY ${TranslationCacheTable.columnEdition}',
      ),
    );
    return {
      for (final row in rows) row['edition']! as String: row['n']! as int,
    };
  }

  Future<void> putSurah(String edition, int sura, String payload) async {
    await _guard(
      'cache translation $edition/$sura',
      () => _db.insert(TranslationCacheTable.name, {
        TranslationCacheTable.columnEdition: edition,
        TranslationCacheTable.columnSura: sura,
        TranslationCacheTable.columnPayload: payload,
        TranslationCacheTable.columnFetchedAt:
            DateTime.now().millisecondsSinceEpoch,
      }, conflictAlgorithm: ConflictAlgorithm.replace),
    );
  }

  static Future<T> _guard<T>(String what, Future<T> Function() action) async {
    try {
      return await action();
    } on DatabaseException catch (error) {
      throw AppDatabaseException('could not $what', error);
    }
  }
}
