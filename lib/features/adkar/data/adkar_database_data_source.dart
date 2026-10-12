import 'package:sqflite/sqflite.dart';

import '../../../core/database/app_database.dart';
import '../domain/adkar.dart';
import 'adkar_table.dart';

/// Reads the Adkar catalog from the user database — already seeded by
/// `AdkarTable.migrations` itself (see `adkar_seed_data.dart`), so there is
/// nothing to write here.
///
/// Mirrors `BookmarkDatabaseDataSource`: this layer knows SQL and column
/// names, the repository above it knows the domain. Every method translates
/// sqflite's [DatabaseException] into [AppDatabaseException] so nothing
/// storage-shaped escapes past here.
class AdkarDatabaseDataSource {
  final Database _db;

  const AdkarDatabaseDataSource(this._db);

  /// Reads the whole catalog back, categories and their dhikr in the same
  /// order they were imported in.
  Future<List<AdkarCategory>> getAllCategories() async {
    final categoryRows = await _guard(
      'read the adkar categories',
      () => _db.query(
        AdkarTable.categoriesName,
        orderBy: AdkarTable.columnCategorySortOrder,
      ),
    );
    final dhikrRows = await _guard(
      'read the adkar dhikr',
      () => _db.query(
        AdkarTable.dhikrName,
        orderBy:
            '${AdkarTable.columnDhikrCategoryId}, ${AdkarTable.columnDhikrSortOrder}',
      ),
    );

    final dhikrByCategory = <int, List<AdkarDhikr>>{};
    for (final row in dhikrRows) {
      final categoryId = row[AdkarTable.columnDhikrCategoryId] as int;
      (dhikrByCategory[categoryId] ??= []).add(
        AdkarDhikr(
          id: row[AdkarTable.columnDhikrOriginalId] as int,
          text: row[AdkarTable.columnDhikrText] as String,
          count: row[AdkarTable.columnDhikrRepeatCount] as int?,
          translation: row[AdkarTable.columnDhikrTranslation] as String?,
          transliteration:
              row[AdkarTable.columnDhikrTransliteration] as String?,
          reference: row[AdkarTable.columnDhikrReference] as String?,
          audioFilename: row[AdkarTable.columnDhikrAudioFilename] as String?,
        ),
      );
    }

    return categoryRows
        .map(
          (row) => AdkarCategory(
            id: row[AdkarTable.columnCategoryId] as int,
            name: row[AdkarTable.columnCategoryName] as String,
            items:
                dhikrByCategory[row[AdkarTable.columnCategoryId] as int] ??
                const [],
          ),
        )
        .toList(growable: false);
  }

  static Future<T> _guard<T>(String what, Future<T> Function() action) async {
    try {
      return await action();
    } on DatabaseException catch (error) {
      throw AppDatabaseException('could not $what', error);
    }
  }
}
