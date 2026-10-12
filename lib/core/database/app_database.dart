import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart';

/// One numbered step in a table's schema history.
///
/// A migration is declared once and never edited afterwards: [statements] are
/// what an install at `version - 1` has to run to reach [version], so changing
/// a shipped step would leave upgraded and freshly-installed devices on
/// different schemas. New work goes in a new [SchemaMigration].
@immutable
class SchemaMigration {
  /// Schema version this step produces. Steps run in ascending order.
  final int version;

  /// Statements applied, in order, to reach [version].
  final List<String> statements;

  /// Runs after [statements], for a step that has to look at the schema
  /// first — see [addColumnIfMissing].
  final Future<void> Function(DatabaseExecutor db)? run;

  const SchemaMigration({
    required this.version,
    this.statements = const [],
    this.run,
  });

  /// Adds [column] to [table] unless it is already there, plus an index on
  /// it. For repairing databases that skipped a column's original step —
  /// a plain `ALTER TABLE ... ADD COLUMN` fails on every install that has it.
  static Future<void> addColumnIfMissing(
    DatabaseExecutor db, {
    required String table,
    required String column,
    required String type,
  }) async {
    final columns = await db.rawQuery('PRAGMA table_info($table)');
    if (!columns.any((c) => c['name'] == column)) {
      await db.execute('ALTER TABLE $table ADD COLUMN $column $type');
    }
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_${table}_$column ON $table ($column)',
    );
  }
}

/// Raised when the user database cannot be opened, read or written.
///
/// sqflite throws its own [DatabaseException], which is a storage-layer type;
/// this wraps it so the repositories above can catch one thing and the UI can
/// show a message instead of a stack trace.
class AppDatabaseException implements Exception {
  final String message;
  final Object? cause;

  const AppDatabaseException(this.message, [this.cause]);

  @override
  String toString() =>
      'AppDatabaseException: $message${cause == null ? '' : ' ($cause)'}';
}

/// The app's *writable* store, for data the user creates.
///
/// Deliberately a second database rather than a table inside `quran.db`:
/// `QuranDatabase` opens the bundled asset read-only and re-copies it over the
/// on-device file whenever the shipped asset changes size, which is how a Quran
/// data update reaches existing installs. Anything the user had saved in that
/// file would be destroyed by the next such update, so user data gets its own
/// file with its own version history.
class AppDatabase {
  const AppDatabase._();

  /// Filename of the on-device user database.
  static const String fileName = 'quran_user.db';

  static Database? _db;

  /// The shared connection, opened on first use.
  ///
  /// [migrations] describe the whole schema; the version opened is the highest
  /// version among them, so adding a step is the only thing needed to ship a
  /// schema change.
  static Future<Database> instance({
    required List<SchemaMigration> migrations,
  }) async {
    return _db ??= await open(migrations: migrations);
  }

  /// Opens a connection without memoizing it.
  ///
  /// [path] exists for tests, which pass [inMemoryDatabasePath] to get a fresh
  /// schema per test without touching the device's documents directory.
  static Future<Database> open({
    required List<SchemaMigration> migrations,
    String? path,
  }) async {
    if (migrations.isEmpty) {
      throw const AppDatabaseException('no schema migrations were declared');
    }
    final ordered = [...migrations]
      ..sort((a, b) => a.version.compareTo(b.version));

    final dbPath = path ?? p.join(await _documentsPath(), fileName);
    await _backupBeforeUpgrade(dbPath, to: ordered.last.version);

    try {
      return await openDatabase(
        dbPath,
        version: ordered.last.version,
        onConfigure: (db) async {
          // Off by default in SQLite, and it has to be set outside a
          // transaction — which is exactly what onConfigure is for.
          await db.execute('PRAGMA foreign_keys = ON');
        },
        onCreate: (db, version) => _apply(db, ordered, from: 0, to: version),
        onUpgrade: (db, from, to) => _apply(db, ordered, from: from, to: to),
        // A build older than the file it finds cannot know what the newer
        // schema contains. User data is recoverable (bookmarks are re-savable),
        // an unreadable database is not, so the file is rebuilt empty.
        onDowngrade: onDatabaseDowngradeDelete,
      );
    } on DatabaseException catch (error) {
      throw AppDatabaseException('could not open $fileName', error);
    }
  }

  /// Closes and forgets the shared connection. Used by tests between cases.
  static Future<void> close() async {
    await _db?.close();
    _db = null;
  }

  /// Runs every migration in `(from, to]`.
  ///
  /// The same path serves a fresh install (`from: 0`, so every step runs) and
  /// an upgrade, which means the schema an upgraded device ends on is the same
  /// one a new install is created with — there is no second copy of the DDL to
  /// drift out of step. sqflite already wraps both callbacks in a transaction,
  /// so a step that fails rolls the whole run back.
  static Future<void> _apply(
    Database db,
    List<SchemaMigration> migrations, {
    required int from,
    required int to,
  }) async {
    var batch = db.batch();
    for (final migration in migrations) {
      if (migration.version <= from || migration.version > to) continue;
      for (final statement in migration.statements) {
        batch.execute(statement);
      }
      final run = migration.run;
      if (run != null) {
        // it reads the schema, so everything before it has to be applied
        await batch.commit(noResult: true);
        await run(db);
        batch = db.batch();
      }
    }
    await batch.commit(noResult: true);
    debugPrint('AppDatabase: schema migrated from v$from to v$to');
  }

  /// Copies the on-device file to `quran_user.db.v<N>.bak` before it is
  /// migrated from version N — backup → migrate, so a migration that went
  /// wrong never costs the reader their notes, tags or sessions. One copy
  /// per version reached, never overwritten. A failed backup is logged and
  /// the (transactional) migration still runs: refusing to open would lose
  /// access to everything, which is worse.
  static Future<void> _backupBeforeUpgrade(
    String dbPath, {
    required int to,
  }) async {
    if (dbPath == inMemoryDatabasePath) return;
    final file = File(dbPath);
    if (!file.existsSync()) return;
    try {
      final probe = await openReadOnlyDatabase(dbPath);
      final from = await probe.getVersion();
      await probe.close();
      if (from <= 0 || from >= to) return;
      final backup = File('$dbPath.v$from.bak');
      if (backup.existsSync()) return;
      await file.copy(backup.path);
      debugPrint('AppDatabase: backed up v$from to ${backup.path}');
    } catch (error) {
      debugPrint('AppDatabase: pre-migration backup failed ($error)');
    }
  }

  static Future<String> _documentsPath() async {
    try {
      return (await getApplicationDocumentsDirectory()).path;
    } catch (error) {
      throw AppDatabaseException('no writable documents directory', error);
    }
  }
}
