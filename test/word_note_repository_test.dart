// The word-note store, exercised against a real SQLite database rather than a
// stand-in: the schema, its unique constraint, and the CRUD paths. See
// `tag_repository_test.dart` for why this runs outside `testWidgets`.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:quran_app/core/database/app_database.dart';
import 'package:quran_app/features/notes/data/word_note_database_data_source.dart';
import 'package:quran_app/features/notes/data/word_note_repository_impl.dart';
import 'package:quran_app/features/notes/data/word_note_table.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  late Directory tempDir;
  late Database db;
  late WordNoteRepositoryImpl repository;

  String dbPath([String name = 'user.db']) => p.join(tempDir.path, name);

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('quran_notes_test');
    db = await AppDatabase.open(
      migrations: [...WordNoteTable.migrations],
      path: dbPath(),
    );
    repository = WordNoteRepositoryImpl(WordNoteDatabaseDataSource(db));
  });

  tearDown(() async {
    if (db.isOpen) await db.close();
    tempDir.deleteSync(recursive: true);
  });

  group('schema', () {
    test('is created at the latest declared version', () async {
      expect(await db.getVersion(), 4);
    });
  });

  test('a saved note is read back for its page, trimmed', () async {
    await repository.saveNote(
      surahNumber: 2,
      ayahNumber: 255,
      wordIndex: 3,
      pageNumber: 42,
      text: '  mercy, not anger  ',
    );

    final onPage = await repository.getNotesForPage(42);
    expect(onPage, hasLength(1));
    expect(onPage.single.text, 'mercy, not anger');
    expect(onPage.single.wordIndex, 3);

    expect(await repository.getNotesForPage(43), isEmpty);
  });

  test(
    'saving the same word again replaces the text and keeps createdAt',
    () async {
      final first = await repository.saveNote(
        surahNumber: 1,
        ayahNumber: 1,
        wordIndex: 1,
        pageNumber: 1,
        text: 'first',
      );

      // A visible gap so a reset createdAt would be obvious.
      await Future<void>.delayed(const Duration(milliseconds: 5));

      final second = await repository.saveNote(
        surahNumber: 1,
        ayahNumber: 1,
        wordIndex: 1,
        pageNumber: 1,
        text: 'second',
      );

      expect(second.id, first.id);
      expect(second.createdAt, first.createdAt);
      expect(second.updatedAt.isAfter(first.updatedAt), isTrue);

      final onPage = await repository.getNotesForPage(1);
      expect(onPage, hasLength(1));
      expect(onPage.single.text, 'second');
    },
  );

  test('notes on different words of one ayah are independent', () async {
    await repository.saveNote(
      surahNumber: 1,
      ayahNumber: 1,
      wordIndex: 1,
      pageNumber: 1,
      text: 'one',
    );
    await repository.saveNote(
      surahNumber: 1,
      ayahNumber: 1,
      wordIndex: 2,
      pageNumber: 1,
      text: 'two',
    );

    expect(await repository.getNotesForPage(1), hasLength(2));
  });

  test('getNote returns the word\'s note, or null', () async {
    await repository.saveNote(
      surahNumber: 3,
      ayahNumber: 7,
      wordIndex: 0,
      pageNumber: 50,
      text: 'roundel',
    );

    final hit = await repository.getNote(
      surahNumber: 3,
      ayahNumber: 7,
      wordIndex: 0,
    );
    expect(hit?.text, 'roundel');

    final miss = await repository.getNote(
      surahNumber: 3,
      ayahNumber: 7,
      wordIndex: 1,
    );
    expect(miss, isNull);
  });

  test('a note survives closing and reopening the database', () async {
    await repository.saveNote(
      surahNumber: 2,
      ayahNumber: 255,
      wordIndex: 4,
      pageNumber: 42,
      text: 'kept',
    );
    await db.close();

    // As on an app restart: the same file, opened afresh.
    db = await AppDatabase.open(
      migrations: [...WordNoteTable.migrations],
      path: dbPath(),
    );
    repository = WordNoteRepositoryImpl(WordNoteDatabaseDataSource(db));

    final onPage = await repository.getNotesForPage(42);
    expect(onPage, hasLength(1));
    expect(onPage.single.surahNumber, 2);
    expect(onPage.single.ayahNumber, 255);
    expect(onPage.single.wordIndex, 4);
    expect(onPage.single.text, 'kept');
  });

  test('deleteNote removes the row and reports whether it did', () async {
    await repository.saveNote(
      surahNumber: 5,
      ayahNumber: 5,
      wordIndex: 2,
      pageNumber: 100,
      text: 'gone soon',
    );

    expect(
      await repository.deleteNote(surahNumber: 5, ayahNumber: 5, wordIndex: 2),
      isTrue,
    );
    expect(await repository.getNotesForPage(100), isEmpty);

    expect(
      await repository.deleteNote(surahNumber: 5, ayahNumber: 5, wordIndex: 2),
      isFalse,
    );
  });
}
