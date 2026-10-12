// The hadith-note store, exercised against a real SQLite database rather
// than a stand-in — the same reason word_note_repository_test.dart does.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:quran_app/core/database/app_database.dart';
import 'package:quran_app/features/hadith/data/hadith_note_database_data_source.dart';
import 'package:quran_app/features/hadith/data/hadith_note_repository_impl.dart';
import 'package:quran_app/features/hadith/data/hadith_note_table.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  late Directory tempDir;
  late Database db;
  late HadithNoteRepositoryImpl repository;

  String dbPath([String name = 'user.db']) => p.join(tempDir.path, name);

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('quran_hadith_notes_test');
    db = await AppDatabase.open(
      migrations: [...HadithNoteTable.migrations],
      path: dbPath(),
    );
    repository = HadithNoteRepositoryImpl(HadithNoteDatabaseDataSource(db));
  });

  tearDown(() async {
    if (db.isOpen) await db.close();
    tempDir.deleteSync(recursive: true);
  });

  group('schema', () {
    test('is created at the latest declared version', () async {
      // 9 created the table; 14 added its stable hadith_key column; 17 adds
      // it where 14 was skipped.
      expect(await db.getVersion(), 17);
    });
  });

  test('a new note is read back for its hadith, trimmed', () async {
    await repository.addNote(hadithId: 100, text: '  reflect on this  ');

    final notes = await repository.getNotesForHadith(100);
    expect(notes, hasLength(1));
    expect(notes.single.text, 'reflect on this');

    expect(await repository.getNotesForHadith(101), isEmpty);
  });

  test('a hadith can carry several independent notes', () async {
    await repository.addNote(hadithId: 1, text: 'first note');
    await repository.addNote(hadithId: 1, text: 'second note');

    final notes = await repository.getNotesForHadith(1);
    expect(notes, hasLength(2));
    expect(notes.map((n) => n.text), ['first note', 'second note']);
  });

  test('updateNote rewrites the text and keeps createdAt', () async {
    final created = await repository.addNote(hadithId: 5, text: 'first');

    // A visible gap so a reset createdAt would be obvious.
    await Future<void>.delayed(const Duration(milliseconds: 5));

    final updated = await repository.updateNote(
      id: created.id!,
      text: 'edited',
    );

    expect(updated.id, created.id);
    expect(updated.createdAt, created.createdAt);
    expect(updated.updatedAt.isAfter(created.updatedAt), isTrue);
    expect(updated.text, 'edited');

    final notes = await repository.getNotesForHadith(5);
    expect(notes, hasLength(1));
    expect(notes.single.text, 'edited');
  });

  test('deleteNote removes the row and reports whether it did', () async {
    final created = await repository.addNote(hadithId: 9, text: 'gone soon');

    expect(await repository.deleteNote(created.id!), isTrue);
    expect(await repository.getNotesForHadith(9), isEmpty);

    expect(await repository.deleteNote(created.id!), isFalse);
  });
}
