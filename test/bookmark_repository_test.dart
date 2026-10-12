// The bookmark store, exercised against a real SQLite database rather than a
// stand-in: the schema, its unique constraint and its indexes, the CRUD paths,
// the migration runner, the import of the pre-SQLite store, and what happens
// when a write fails.
//
// These run outside `testWidgets` on purpose. sqflite does real I/O, which a
// widget test's FakeAsync zone would never let complete.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:quran_app/core/database/app_database.dart';
import 'package:quran_app/features/bookmarks/data/bookmark_database_data_source.dart';
import 'package:quran_app/features/bookmarks/data/bookmark_repository_impl.dart';
import 'package:quran_app/features/bookmarks/data/bookmark_table.dart';
import 'package:quran_app/features/bookmarks/data/legacy_bookmark_store.dart';
import 'package:quran_app/features/bookmarks/domain/bookmark.dart';
import 'package:quran_app/features/bookmarks/domain/page_bookmark_factory.dart';
import 'package:quran_app/features/quran/data/quran_database_data_source.dart';
import 'package:quran_app/features/quran/data/quran_metadata_repository_impl.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Database quranDb;
  late QuranMetadataRepositoryImpl metadata;

  setUpAll(() async {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    quranDb = await databaseFactory.openDatabase(
      File('assets/quran_app.db').absolute.path,
      options: OpenDatabaseOptions(readOnly: true),
    );
    metadata = QuranMetadataRepositoryImpl(QuranDatabaseDataSource(quranDb));
    await metadata.load();
  });

  tearDownAll(() async => quranDb.close());

  /// A fresh, empty user database per test.
  ///
  /// A throwaway file rather than `inMemoryDatabasePath`: sqflite hands back
  /// the same handle for a path that is already open, so every `:memory:`
  /// database in a test file would be the *same* database. Files also exercise
  /// the path production actually takes, migrations included.
  late Directory tempDir;
  late Database db;
  late BookmarkDatabaseDataSource dataSource;
  late BookmarkRepositoryImpl repository;

  String dbPath([String name = 'user.db']) => p.join(tempDir.path, name);

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('quran_bookmarks_test');
    db = await AppDatabase.open(
      migrations: BookmarkTable.migrations,
      path: dbPath(),
    );
    dataSource = BookmarkDatabaseDataSource(db);
    repository = BookmarkRepositoryImpl(dataSource);
  });

  tearDown(() async {
    if (db.isOpen) await db.close();
    tempDir.deleteSync(recursive: true);
  });

  Bookmark bookmarkFor(int page, {DateTime? at}) =>
      PageBookmarkFactory.create(page, metadata, at: at);

  // ---- schema -------------------------------------------------------------

  group('schema', () {
    test('is created at the latest declared version', () async {
      expect(await db.getVersion(), BookmarkTable.migrations.last.version);
    });

    test('declares the columns the bookmark carries', () async {
      final columns = [
        for (final row in await db.rawQuery(
          'PRAGMA table_info(${BookmarkTable.name})',
        ))
          row['name'] as String,
      ];

      expect(columns, [
        BookmarkTable.columnId,
        BookmarkTable.columnPageNumber,
        BookmarkTable.columnSurahId,
        BookmarkTable.columnAyahNumber,
        BookmarkTable.columnJuzNumber,
        BookmarkTable.columnLabel,
        BookmarkTable.columnCreatedAt,
        BookmarkTable.columnUpdatedAt,
      ]);
    });

    test(
      'indexes the page uniquely, and the columns lists are read by',
      () async {
        final indexes = {
          for (final row in await db.rawQuery(
            'PRAGMA index_list(${BookmarkTable.name})',
          ))
            row['name'] as String: row['unique'] == 1,
        };

        expect(indexes['idx_bookmarks_page_number'], isTrue);
        expect(indexes['idx_bookmarks_created_at'], isFalse);
        expect(indexes['idx_bookmarks_surah_ayah'], isFalse);
        expect(indexes['idx_bookmarks_juz_number'], isFalse);
      },
    );

    test('refuses a page outside the Mushaf', () async {
      await expectLater(
        db.insert(BookmarkTable.name, {
          BookmarkTable.columnPageNumber: 605,
          BookmarkTable.columnSurahId: 1,
          BookmarkTable.columnAyahNumber: 1,
          BookmarkTable.columnJuzNumber: 1,
          BookmarkTable.columnCreatedAt: 0,
          BookmarkTable.columnUpdatedAt: 0,
        }),
        throwsA(isA<DatabaseException>()),
      );
    });

    test('refuses a second bookmark on the same page', () async {
      Map<String, Object?> row() => {
        BookmarkTable.columnPageNumber: 42,
        BookmarkTable.columnSurahId: 2,
        BookmarkTable.columnAyahNumber: 255,
        BookmarkTable.columnJuzNumber: 3,
        BookmarkTable.columnCreatedAt: 0,
        BookmarkTable.columnUpdatedAt: 0,
      };

      await db.insert(BookmarkTable.name, row());
      await expectLater(
        db.insert(BookmarkTable.name, row()),
        throwsA(isA<DatabaseException>()),
      );
    });
  });

  // ---- migrations ---------------------------------------------------------

  group('migrations', () {
    test('a fresh database runs every step', () async {
      // Two steps, the second adding a table, so both a create and an upgrade
      // have something to do.
      const migrations = [
        SchemaMigration(
          version: 1,
          statements: ['CREATE TABLE a (id INTEGER)'],
        ),
        SchemaMigration(
          version: 2,
          statements: ['CREATE TABLE b (id INTEGER)'],
        ),
      ];

      final fresh = await AppDatabase.open(
        migrations: migrations,
        path: dbPath('fresh.db'),
      );
      addTearDown(fresh.close);

      expect(await fresh.getVersion(), 2);
      expect(await fresh.rawQuery('SELECT * FROM a'), isEmpty);
      expect(await fresh.rawQuery('SELECT * FROM b'), isEmpty);
    });

    test('an existing database runs only the steps it is missing', () async {
      final path = dbPath('upgrading.db');

      const v1 = [
        SchemaMigration(
          version: 1,
          statements: ['CREATE TABLE a (id INTEGER)'],
        ),
      ];
      final first = await AppDatabase.open(migrations: v1, path: path);
      await first.insert('a', {'id': 7});
      await first.close();

      const v2 = [
        ...v1,
        SchemaMigration(
          version: 2,
          statements: ['CREATE TABLE b (id INTEGER)'],
        ),
      ];
      final upgraded = await AppDatabase.open(migrations: v2, path: path);
      addTearDown(upgraded.close);

      expect(await upgraded.getVersion(), 2);
      // The new table arrived; the old rows are still there. Re-running step 1
      // would have thrown on the duplicate table.
      expect(await upgraded.rawQuery('SELECT * FROM b'), isEmpty);
      expect(await upgraded.query('a'), [
        {'id': 7},
      ]);
    });

    test('rejects a schema with no steps at all', () {
      expect(
        () => AppDatabase.open(migrations: const [], path: dbPath('none.db')),
        throwsA(isA<AppDatabaseException>()),
      );
    });
  });

  // ---- CRUD ---------------------------------------------------------------

  group('saving', () {
    test('records the Surah, Ayah and Juz the page opens with', () async {
      final saved = await repository.saveBookmark(bookmarkFor(42));
      final page = metadata.getPage(42);

      expect(saved.id, isNotNull);
      expect(saved.pageNumber, 42);
      expect(saved.surahId, page.startSurahId);
      expect(saved.ayahNumber, page.startAyahNumber);
      expect(saved.juzNumber, page.juzNumber);
      expect(saved.label, isNotEmpty);
    });

    test(
      're-saving a page updates it in place, keeping id and created time',
      () async {
        final first = await repository.saveBookmark(bookmarkFor(42));
        final second = await repository.saveBookmark(bookmarkFor(42));

        expect(second.id, first.id);
        expect(second.createdAt, first.createdAt);
        expect(await repository.getBookmarks(), hasLength(1));
      },
    );

    test('a re-save stamps updatedAt without moving createdAt', () async {
      final old = DateTime.now().subtract(const Duration(days: 3));
      await repository.saveBookmark(bookmarkFor(42, at: old));
      final resaved = await repository.saveBookmark(bookmarkFor(42, at: old));

      expect(
        resaved.createdAt.millisecondsSinceEpoch,
        old.millisecondsSinceEpoch,
      );
      expect(resaved.updatedAt.isAfter(resaved.createdAt), isTrue);
    });

    test(
      'clamps a page outside the Mushaf rather than failing the write',
      () async {
        final saved = await repository.saveBookmark(
          bookmarkFor(1).copyWith(pageNumber: 9999),
        );
        expect(saved.pageNumber, 604);
      },
    );

    test('returns the list newest first', () async {
      final now = DateTime.now();
      await repository.saveBookmark(
        bookmarkFor(10, at: now.subtract(const Duration(hours: 2))),
      );
      await repository.saveBookmark(bookmarkFor(20, at: now));
      await repository.saveBookmark(
        bookmarkFor(30, at: now.subtract(const Duration(hours: 1))),
      );

      expect(
        [for (final b in await repository.getBookmarks()) b.pageNumber],
        [20, 30, 10],
      );
    });
  });

  group('removing', () {
    test('removes one page and reports that it did', () async {
      await repository.saveBookmark(bookmarkFor(42));
      await repository.saveBookmark(bookmarkFor(100));

      expect(await repository.removeBookmark(42), isTrue);
      expect(await repository.isBookmarked(42), isFalse);
      expect(await repository.isBookmarked(100), isTrue);
    });

    test('removing an unsaved page is a no-op, not a failure', () async {
      expect(await repository.removeBookmark(300), isFalse);
    });

    test('clear removes every bookmark and reports how many', () async {
      await repository.saveBookmark(bookmarkFor(42));
      await repository.saveBookmark(bookmarkFor(100));

      expect(await repository.clearBookmarks(), 2);
      expect(await repository.getBookmarks(), isEmpty);
    });

    test('clearing an empty list removes nothing', () async {
      expect(await repository.clearBookmarks(), 0);
    });
  });

  // ---- errors -------------------------------------------------------------

  group('failures', () {
    test('a query against a closed database is reported, not leaked', () async {
      await db.close();

      await expectLater(
        repository.getBookmarks(),
        throwsA(isA<AppDatabaseException>()),
      );
    });
  });

  // ---- the pre-SQLite store ----------------------------------------------

  group('importing the old preferences store', () {
    Future<SharedPreferences> prefsWith(List<String> entries) async {
      SharedPreferences.setMockInitialValues({
        LegacyBookmarkStore.bookmarksKey: entries,
      });
      return SharedPreferences.getInstance();
    }

    String legacyEntry(int page, String createdAt, {String? label}) =>
        '{"pageNumber":$page,"createdAt":"$createdAt","label":${label == null ? 'null' : '"$label"'}}';

    test('carries entries over with their context resolved', () async {
      final prefs = await prefsWith([
        legacyEntry(42, '2024-01-02T03:04:05.000', label: 'Al-Baqara'),
      ]);

      final imported = await repository.importLegacyBookmarks(
        legacy: LegacyBookmarkStore(prefs),
        metadata: metadata,
      );

      expect(imported, 1);
      final saved = (await repository.getBookmarks()).single;
      expect(saved.pageNumber, 42);
      expect(saved.label, 'Al-Baqara');
      expect(saved.surahId, metadata.getPage(42).startSurahId);
      // The original save time is kept, so an imported list comes back in the
      // order the reader saved it in.
      expect(saved.createdAt, DateTime.parse('2024-01-02T03:04:05.000'));
    });

    test('clears the old key so the import runs once', () async {
      final prefs = await prefsWith([
        legacyEntry(42, '2024-01-02T03:04:05.000'),
      ]);
      final legacy = LegacyBookmarkStore(prefs);

      await repository.importLegacyBookmarks(
        legacy: legacy,
        metadata: metadata,
      );
      expect(legacy.hasPendingBookmarks, isFalse);

      // A second run has nothing to do and cannot duplicate the row.
      expect(
        await repository.importLegacyBookmarks(
          legacy: legacy,
          metadata: metadata,
        ),
        0,
      );
      expect(await repository.getBookmarks(), hasLength(1));
    });

    test('drops an unreadable entry and keeps the rest', () async {
      final prefs = await prefsWith([
        legacyEntry(42, '2024-01-02T03:04:05.000'),
        'not json at all',
        legacyEntry(100, '2024-01-03T03:04:05.000'),
      ]);

      final imported = await repository.importLegacyBookmarks(
        legacy: LegacyBookmarkStore(prefs),
        metadata: metadata,
      );

      expect(imported, 2);
      expect(
        [for (final b in await repository.getBookmarks()) b.pageNumber],
        [100, 42],
      );
    });

    test('leaves a page that has already been bookmarked alone', () async {
      await repository.saveBookmark(
        bookmarkFor(42).copyWith(label: 'saved since'),
      );
      final prefs = await prefsWith([
        legacyEntry(42, '2020-01-01T00:00:00.000', label: 'from the old build'),
      ]);

      expect(
        await repository.importLegacyBookmarks(
          legacy: LegacyBookmarkStore(prefs),
          metadata: metadata,
        ),
        0,
      );
      expect((await repository.getBookmarks()).single.label, 'saved since');
    });

    test('does nothing when there is no old store', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();

      expect(
        await repository.importLegacyBookmarks(
          legacy: LegacyBookmarkStore(prefs),
          metadata: metadata,
        ),
        0,
      );
    });
  });

  // ---- the data source's bulk path ---------------------------------------

  test('insertMissing is atomic and skips pages already saved', () async {
    await repository.saveBookmark(bookmarkFor(42));

    final inserted = await dataSource.insertMissing([
      bookmarkFor(42),
      bookmarkFor(100),
      bookmarkFor(200),
    ]);

    expect(inserted, 2);
    expect(await repository.getBookmarks(), hasLength(3));
  });
}
