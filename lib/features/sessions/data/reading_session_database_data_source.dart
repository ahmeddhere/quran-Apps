import 'package:sqflite/sqflite.dart';

import '../../../core/database/app_database.dart';
import '../../fiqh/domain/fiqh_reading_position.dart';
import '../../hadith/domain/hadith_reading_position.dart';
import '../../settings/domain/scrolling_mode.dart';
import '../domain/reading_session.dart';
import 'reading_session_table.dart';

/// Reads and writes reading-session rows in the user database.
///
/// Mirrors `BookmarkDatabaseDataSource`: this layer knows SQL and column
/// names, the repository above it knows the domain.
class ReadingSessionDatabaseDataSource {
  final Database _db;

  const ReadingSessionDatabaseDataSource(this._db);

  Future<List<ReadingSession>> getAll() async {
    final rows = await _guard(
      'read reading sessions',
      () => _db.query(
        ReadingSessionTable.name,
        orderBy: ReadingSessionTable.orderByRecent,
      ),
    );
    return rows.map(_fromRow).toList(growable: false);
  }

  Future<ReadingSession> upsert(ReadingSession session) {
    final values = _toValues(session);
    return _guard('save reading session ${session.id}', () async {
      await _db.insert(
        ReadingSessionTable.name,
        values,
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
      return session;
    });
  }

  Future<int> delete(String id) {
    return _guard(
      'delete reading session $id',
      () => _db.delete(
        ReadingSessionTable.name,
        where: '${ReadingSessionTable.columnId} = ?',
        whereArgs: [id],
      ),
    );
  }

  /// Clears the active flag on every row of [id]'s own kind (Mushaf, Hadith
  /// or Fiqh) and sets it on [id] alone, in one transaction — what keeps
  /// "exactly one active session per reader" true regardless of how many
  /// callers race to switch it. Returns null if [id] does not exist.
  Future<ReadingSession?> activate(String id) {
    return _guard('activate reading session $id', () async {
      return _db.transaction((txn) async {
        final target = await txn.query(
          ReadingSessionTable.name,
          where: '${ReadingSessionTable.columnId} = ?',
          whereArgs: [id],
          limit: 1,
        );
        if (target.isEmpty) return null;
        await txn.update(
          ReadingSessionTable.name,
          {ReadingSessionTable.columnIsActive: 0},
          where: ReadingSessionTable.whereKind(_fromRow(target.first).kind),
        );
        final updated = await txn.update(
          ReadingSessionTable.name,
          {ReadingSessionTable.columnIsActive: 1},
          where: '${ReadingSessionTable.columnId} = ?',
          whereArgs: [id],
        );
        if (updated == 0) return null;

        final rows = await txn.query(
          ReadingSessionTable.name,
          where: '${ReadingSessionTable.columnId} = ?',
          whereArgs: [id],
          limit: 1,
        );
        return rows.isEmpty ? null : _fromRow(rows.first);
      });
    });
  }

  static Map<String, Object?> _toValues(ReadingSession session) => {
    ReadingSessionTable.columnId: session.id,
    ReadingSessionTable.columnTitle: session.title,
    ReadingSessionTable.columnLastSurah: session.lastSurah,
    ReadingSessionTable.columnLastAyah: session.lastAyah,
    ReadingSessionTable.columnLastPage: session.lastPage,
    ReadingSessionTable.columnReadingMode: session.readingMode.name,
    ReadingSessionTable.columnCreatedAt:
        session.createdAt.millisecondsSinceEpoch,
    ReadingSessionTable.columnLastReadAt:
        session.lastReadAt.millisecondsSinceEpoch,
    ReadingSessionTable.columnIsActive: session.isActive ? 1 : 0,
    ReadingSessionTable.columnHadithBookId: session.hadith?.bookId,
    ReadingSessionTable.columnHadithChapterId: session.hadith?.chapterId,
    ReadingSessionTable.columnHadithId: session.hadith?.hadithId,
    ReadingSessionTable.columnHadithKey: session.hadith?.hadithKey,
    ReadingSessionTable.columnFiqhBook: session.fiqh?.bookTitle,
    ReadingSessionTable.columnFiqhEntry: session.fiqh?.entryIndex,
    ReadingSessionTable.columnFiqhEntryTitle: session.fiqh?.entryTitle,
  };

  static ReadingSession _fromRow(Map<String, Object?> row) => ReadingSession(
    id: row[ReadingSessionTable.columnId] as String,
    title: row[ReadingSessionTable.columnTitle] as String,
    lastSurah: row[ReadingSessionTable.columnLastSurah] as int,
    lastAyah: row[ReadingSessionTable.columnLastAyah] as int,
    lastPage: row[ReadingSessionTable.columnLastPage] as int,
    // `firstWhere`/`orElse` rather than `byName`: a mode name persisted by an
    // older build (e.g. the pre-Khatma `continuous`/`hizb`/`maqra`/`surah`
    // values) is no longer one of [ScrollingMode.values], and this degrades
    // that row to the default rather than throwing.
    readingMode: ScrollingMode.values.firstWhere(
      (mode) => mode.name == row[ReadingSessionTable.columnReadingMode],
      orElse: () => ScrollingMode.juz,
    ),
    createdAt: DateTime.fromMillisecondsSinceEpoch(
      row[ReadingSessionTable.columnCreatedAt] as int,
    ),
    lastReadAt: DateTime.fromMillisecondsSinceEpoch(
      row[ReadingSessionTable.columnLastReadAt] as int,
    ),
    isActive: (row[ReadingSessionTable.columnIsActive] as int) == 1,
    hadith: _hadithFromRow(row),
    fiqh: _fiqhFromRow(row),
  );

  /// The row's Fiqh position, or null for any other session — again only
  /// when whole.
  static FiqhReadingPosition? _fiqhFromRow(Map<String, Object?> row) {
    final book = row[ReadingSessionTable.columnFiqhBook] as String?;
    final entry = row[ReadingSessionTable.columnFiqhEntry] as int?;
    if (book == null || entry == null) return null;
    return FiqhReadingPosition(
      bookTitle: book,
      entryIndex: entry,
      entryTitle: row[ReadingSessionTable.columnFiqhEntryTitle] as String?,
    );
  }

  /// The row's Hadith position, or null for a Mushaf session. A row with
  /// only some of the three ids is treated as a Mushaf one rather than
  /// restoring a position that was never whole.
  static HadithReadingPosition? _hadithFromRow(Map<String, Object?> row) {
    final bookId = row[ReadingSessionTable.columnHadithBookId] as int?;
    final chapterId = row[ReadingSessionTable.columnHadithChapterId] as int?;
    final hadithId = row[ReadingSessionTable.columnHadithId] as int?;
    if (bookId == null || chapterId == null || hadithId == null) return null;
    return HadithReadingPosition(
      bookId: bookId,
      chapterId: chapterId,
      hadithId: hadithId,
      hadithKey: row[ReadingSessionTable.columnHadithKey] as String?,
    );
  }

  /// Runs [action], re-throwing storage failures as [AppDatabaseException].
  static Future<T> _guard<T>(String what, Future<T> Function() action) async {
    try {
      return await action();
    } on DatabaseException catch (error) {
      throw AppDatabaseException('could not $what', error);
    }
  }
}
