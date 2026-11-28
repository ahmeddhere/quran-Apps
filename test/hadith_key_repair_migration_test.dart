// The v17 repair step: a user database that reached v14/v15 before
// hadith_notes / hadith_tags got their hadith_key step never ran it, and the
// reconciler failed on every launch ("no such column: hadith_key").
//
// Outside `testWidgets` on purpose: sqflite does real I/O.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:quran_app/core/database/app_database.dart';
import 'package:quran_app/features/hadith/data/hadith_bookmark_table.dart';
import 'package:quran_app/features/hadith/data/hadith_note_table.dart';
import 'package:quran_app/features/sessions/data/reading_session_table.dart';
import 'package:quran_app/features/tags/data/hadith_tag_table.dart';
import 'package:quran_app/features/tags/data/tag_table.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

List<SchemaMigration> get _migrations => [
  ...TagTable.migrations,
  ...ReadingSessionTable.migrations,
  ...HadithNoteTable.migrations,
  ...HadithTagTable.migrations,
  ...HadithBookmarkTable.migrations,
];

/// The version a full upgrade lands on — whatever step is newest.
int get _latest =>
    _migrations.map((m) => m.version).reduce((a, b) => a > b ? a : b);

Future<Set<String>> _columns(Database db, String table) async => {
  for (final row in await db.rawQuery('PRAGMA table_info($table)'))
    row['name'] as String,
};

void main() {
  late Directory dir;

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  setUp(() async => dir = await Directory.systemTemp.createTemp('hk_repair'));
  tearDown(() async => dir.delete(recursive: true));

  test('adds hadith_key to a v16 database that missed it, keeping rows',
      () async {
    final path = p.join(dir.path, 'user.db');
    // The schema such a phone has: v16, but without the two tables' v14 step.
    final old = await AppDatabase.open(
      path: path,
      migrations: [
        for (final m in _migrations)
          if (m.version <= 16 && !(m.version == 14 && m.statements.isNotEmpty))
            m,
      ],
    );
    expect(await _columns(old, HadithNoteTable.name),
        isNot(contains(HadithNoteTable.columnHadithKey)));
    await old.insert(HadithNoteTable.name, {
      HadithNoteTable.columnHadithId: 7,
      HadithNoteTable.columnText: 'kept',
      HadithNoteTable.columnCreatedAt: 1,
      HadithNoteTable.columnUpdatedAt: 1,
    });
    await old.close();

    final db = await AppDatabase.open(path: path, migrations: _migrations);
    expect(await db.getVersion(), _latest);
    expect(await _columns(db, HadithNoteTable.name),
        contains(HadithNoteTable.columnHadithKey));
    expect(await _columns(db, HadithTagTable.name),
        contains(HadithTagTable.columnHadithKey));
    final notes = await db.query(HadithNoteTable.name);
    expect(notes.single[HadithNoteTable.columnText], 'kept');
    await db.close();
  });

  test('is a no-op on a database that already has the column', () async {
    final path = p.join(dir.path, 'user.db');
    final v16 = await AppDatabase.open(
      path: path,
      migrations: [for (final m in _migrations) if (m.version <= 16) m],
    );
    await v16.close();

    final db = await AppDatabase.open(path: path, migrations: _migrations);
    expect(await db.getVersion(), _latest);
    expect(await _columns(db, HadithNoteTable.name),
        contains(HadithNoteTable.columnHadithKey));
    await db.close();
  });

  test('a fresh install gets the column once', () async {
    final db = await AppDatabase.open(
      path: p.join(dir.path, 'user.db'),
      migrations: _migrations,
    );
    expect(await _columns(db, HadithTagTable.name),
        contains(HadithTagTable.columnHadithKey));
    await db.close();
  });
}
