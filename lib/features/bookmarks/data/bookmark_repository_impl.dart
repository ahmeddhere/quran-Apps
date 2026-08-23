import 'package:flutter/foundation.dart';

import '../../quran/domain/quran_metadata_repository.dart';
import '../domain/bookmark.dart';
import '../domain/bookmark_repository.dart';
import '../domain/page_bookmark_factory.dart';
import 'bookmark_database_data_source.dart';
import 'legacy_bookmark_store.dart';

/// SQLite-backed bookmark repository.
///
/// A thin domain face over [BookmarkDatabaseDataSource]: the data source owns
/// the SQL, this owns the rules that are not SQL — stamping `updatedAt` on a
/// save, and carrying the pre-SQLite store over on first launch.
class BookmarkRepositoryImpl implements BookmarkRepository {
  final BookmarkDatabaseDataSource _dataSource;

  const BookmarkRepositoryImpl(this._dataSource);

  @override
  Future<List<Bookmark>> getBookmarks() => _dataSource.getAll();

  @override
  Future<Bookmark> saveBookmark(Bookmark bookmark) {
    // The write time is the repository's to set, not the caller's: a bookmark
    // restored by Undo keeps the createdAt it was first saved with, so it
    // returns to its old place in the list rather than jumping to the top.
    return _dataSource.upsert(bookmark.copyWith(updatedAt: DateTime.now()));
  }

  @override
  Future<bool> removeBookmark(int pageNumber) async =>
      await _dataSource.deleteByPage(pageNumber) > 0;

  @override
  Future<int> clearBookmarks() => _dataSource.deleteAll();

  @override
  Future<bool> isBookmarked(int pageNumber) =>
      _dataSource.existsForPage(pageNumber);

  /// Moves any bookmarks left in the old preferences store into the database,
  /// resolving the Surah/Ayah/Juz' each page carries.
  ///
  /// Idempotent in both directions: rows whose page is already bookmarked are
  /// ignored, and the old key is cleared only after the insert commits, so a
  /// crash part-way through leaves the entries to be retried rather than lost.
  /// Returns how many rows were carried over.
  Future<int> importLegacyBookmarks({
    required LegacyBookmarkStore legacy,
    required QuranMetadataRepository metadata,
  }) async {
    if (!legacy.hasPendingBookmarks) return 0;

    final records = legacy.read();
    final imported = await _dataSource.insertMissing([
      for (final record in records)
        PageBookmarkFactory.create(
          record.pageNumber,
          metadata,
          // The original save time is preserved, so an imported list comes
          // back in the order the reader saved it in.
          at: record.createdAt,
          // A label the old build recorded wins over the freshly resolved one,
          // since it is what that reader actually saw on the row; entries
          // saved without one fall back to the resolved Surah name.
        ).copyWith(label: record.label),
    ]);

    await legacy.clear();
    if (imported > 0) {
      debugPrint('BookmarkRepository: imported $imported legacy bookmarks');
    }
    return imported;
  }
}
