// Advanced Options' backup: the Quran for Android JSON shape, the CSV copy,
// and the round trip — export, delete a bookmark, import, and the bookmark is
// back with its id and its tags. Runs against real SQLite (sqflite ffi) and
// the bundled Quran metadata, outside `testWidgets` so the I/O completes.

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:quran_app/core/database/app_database.dart';
import 'package:quran_app/features/backup/data/quran_backup_service.dart';
import 'package:quran_app/features/backup/domain/quran_backup.dart';
import 'package:quran_app/features/bookmarks/data/bookmark_table.dart';
import 'package:quran_app/features/bookmarks/data/bookmark_tag_table.dart';
import 'package:quran_app/features/hadith/data/hadith_bookmark_table.dart';
import 'package:quran_app/features/hadith/data/hadith_note_table.dart';
import 'package:quran_app/features/notes/data/word_note_table.dart';
import 'package:quran_app/features/quran/data/quran_database_data_source.dart';
import 'package:quran_app/features/quran/data/quran_metadata_repository_impl.dart';
import 'package:quran_app/features/reading_progress/data/last_page_table.dart';
import 'package:quran_app/features/reading_progress/data/recent_pages_store.dart';
import 'package:quran_app/features/sessions/data/reading_session_table.dart';
import 'package:quran_app/features/tags/data/ayah_tag_table.dart';
import 'package:quran_app/features/tags/data/hadith_tag_table.dart';
import 'package:quran_app/features/tags/data/tag_table.dart';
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

  late Directory tempDir;
  late Database db;
  late QuranBackupService service;
  late SharedPreferences prefs;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('quran_backup_test');
    db = await AppDatabase.open(
      migrations: [
        ...BookmarkTable.migrations,
        ...TagTable.migrations,
        ...AyahTagTable.migrations,
        ...BookmarkTagTable.migrations,
        ...LastPageTable.migrations,
        ...WordNoteTable.migrations,
        ...ReadingSessionTable.migrations,
        ...HadithNoteTable.migrations,
        ...HadithTagTable.migrations,
        ...HadithBookmarkTable.migrations,
      ],
      path: p.join(tempDir.path, 'user.db'),
    );
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
    service = QuranBackupService(
      db,
      metadata,
      prefs: prefs,
      baseDirectory: () async => tempDir,
    );
  });

  /// One row in each of the app's own tables, plus user-data preferences
  /// and one setting that must never travel with a backup.
  Future<void> seedAppData() async {
    await db.insert(WordNoteTable.name, {
      'id': 3,
      'surah_number': 2,
      'ayah_number': 255,
      'word_index': 1,
      'page_number': 42,
      'text': 'Ayat al-Kursi',
      'created_at': 1,
      'updated_at': 2,
    });
    await db.insert(HadithNoteTable.name, {
      'id': 5,
      'hadith_id': 10,
      'hadith_key': 'bukhari:1',
      'text': 'niyyah',
      'created_at': 1,
      'updated_at': 1,
    });
    await db.insert(HadithTagTable.name, {
      'id': 6,
      'tag_id': 4,
      'hadith_id': 10,
      'hadith_key': 'bukhari:1',
      'created_at': 1,
    });
    await db.insert(HadithBookmarkTable.name, {
      'id': 8,
      'hadith_id': 10,
      'hadith_key': 'bukhari:1',
      'created_at': 1,
    });
    await db.insert(ReadingSessionTable.name, {
      'id': 'main',
      'title': 'Khatma',
      'last_surah': 2,
      'last_ayah': 5,
      'last_page': 2,
      'reading_mode': 'mushaf',
      'created_at': 1,
      'last_read_at': 2,
      'is_active': 1,
    });
    await prefs.setString('tasbih.counters', '{"a":{"count":33}}');
    await prefs.setStringList('adkar.favorites', ['1', '7']);
    await prefs.setInt('last_read_page', 42);
    await prefs.setString('theme_mode', 'dark');
  }

  tearDown(() async {
    if (db.isOpen) await db.close();
    tempDir.deleteSync(recursive: true);
  });

  /// Seconds-precise timestamps, so the ms ↔ s round trip is exact.
  const t1 = 1700000000;
  const t2 = 1700000100;
  const t3 = 1700000200;

  Future<void> seed() async {
    await db.insert(TagTable.name, {
      TagTable.columnId: 4,
      TagTable.columnName: 'Dua',
      TagTable.columnCreatedAt: 0,
    });
    await db.insert(TagTable.name, {
      TagTable.columnId: 9,
      TagTable.columnName: 'Hifz, review',
      TagTable.columnCreatedAt: 0,
    });
    Future<void> bookmark(int id, int page, int ts) async {
      final context = metadata.getPage(page);
      await db.insert(BookmarkTable.name, {
        BookmarkTable.columnId: id,
        BookmarkTable.columnPageNumber: page,
        BookmarkTable.columnSurahId: context.startSurahId,
        BookmarkTable.columnAyahNumber: context.startAyahNumber,
        BookmarkTable.columnJuzNumber: context.juzNumber,
        BookmarkTable.columnCreatedAt: ts * 1000,
        BookmarkTable.columnUpdatedAt: ts * 1000,
      });
    }

    await bookmark(7, 3, t1);
    await bookmark(12, 50, t2);
    // An ayah bookmark: a verse other than the one its page opens with.
    final page2 = metadata.getPage(2);
    await db.insert(BookmarkTable.name, {
      BookmarkTable.columnId: 15,
      BookmarkTable.columnPageNumber: 2,
      BookmarkTable.columnSurahId: page2.startSurahId,
      BookmarkTable.columnAyahNumber: page2.startAyahNumber + 1,
      BookmarkTable.columnJuzNumber: page2.juzNumber,
      BookmarkTable.columnCreatedAt: t3 * 1000,
      BookmarkTable.columnUpdatedAt: t3 * 1000,
    });
    for (final link in [(7, 4), (7, 9), (12, 9)]) {
      await db.insert(BookmarkTagTable.name, {
        BookmarkTagTable.columnBookmarkId: link.$1,
        BookmarkTagTable.columnTagId: link.$2,
        BookmarkTagTable.columnAddedDate: 0,
      });
    }
    await RecentPagesStore(
      db,
    ).record(40, at: DateTime.fromMillisecondsSinceEpoch(t2 * 1000));
  }

  test('export writes the Quran for Android JSON shape', () async {
    await seed();
    final page2 = metadata.getPage(2);
    final file = await service.exportJson();

    expect(file.path, p.join(tempDir.path, 'backups', 'quran_android.backup'));
    final json = jsonDecode(await file.readAsString()) as Map<String, Object?>;
    // Quran for Android's three lists first; this app's own data after them.
    expect(json.keys.take(3), ['tags', 'bookmarks', 'recentPages']);
    expect(json.keys, containsAll([...QuranBackup.tableKeys, 'preferences']));
    expect(json['tags'], [
      {'id': 4, 'name': 'Dua'},
      {'id': 9, 'name': 'Hifz, review'},
    ]);
    expect(json['bookmarks'], [
      // Page bookmarks carry no sura/ayah keys at all.
      {
        'id': 7,
        'page': 3,
        'timestamp': t1,
        'tags': [4, 9],
      },
      {
        'id': 12,
        'page': 50,
        'timestamp': t2,
        'tags': [9],
      },
      {
        'id': 15,
        'sura': page2.startSurahId,
        'ayah': page2.startAyahNumber + 1,
        'page': 2,
        'timestamp': t3,
        'tags': <int>[],
      },
    ]);
    expect(json['recentPages'], [
      {'page': 40, 'timestamp': t2},
    ]);
  });

  test(
    'CSV export: header, bookmark rows with tag names, recent rows',
    () async {
      await seed();
      final page2 = metadata.getPage(2);
      final file = await service.exportCsv();

      expect(p.basename(file.path), 'quran_android.backup.csv');
      final lines = (await file.readAsString()).trimRight().split('\r\n');
      expect(lines, [
        'type,sura,ayah,page,timestamp,tags',
        'bookmark,,,3,$t1,"Dua;Hifz, review"',
        'bookmark,,,50,$t2,"Hifz, review"',
        'bookmark,${page2.startSurahId},${page2.startAyahNumber + 1},2,$t3,',
        'recent,,,40,$t2,',
      ]);
    },
  );

  test(
    'export, delete one bookmark, import: it is back with id and tags',
    () async {
      await seed();
      final before = await service.read();
      final file = await service.exportJson();

      await db.delete(
        BookmarkTable.name,
        where: '${BookmarkTable.columnId} = ?',
        whereArgs: [7],
      );
      // The cascade took its tag links with it.
      expect(
        await db.query(
          BookmarkTagTable.name,
          where: '${BookmarkTagTable.columnBookmarkId} = 7',
        ),
        isEmpty,
      );

      final backup = QuranBackup.decode(await file.readAsString());
      expect(backup.bookmarks, hasLength(3));
      expect(backup.tags, hasLength(2));
      await service.restore(backup);

      final restored = await db.query(
        BookmarkTable.name,
        where: '${BookmarkTable.columnId} = 7',
      );
      expect(restored, hasLength(1));
      expect(restored.single[BookmarkTable.columnPageNumber], 3);
      final links = await db.query(
        BookmarkTagTable.name,
        columns: [BookmarkTagTable.columnTagId],
        where: '${BookmarkTagTable.columnBookmarkId} = 7',
        orderBy: BookmarkTagTable.columnTagId,
      );
      expect(links.map((row) => row[BookmarkTagTable.columnTagId]), [4, 9]);

      // And the whole backup reads back exactly as it was exported.
      expect((await service.read()).encode(), before.encode());
    },
  );

  test('import replaces everything that was there', () async {
    await seed();
    await service.restore(
      QuranBackup.decode(
        jsonEncode({
          'tags': [
            {'id': 30, 'name': 'New'},
          ],
          'bookmarks': [
            {
              'id': 100,
              'page': 604,
              'timestamp': t1,
              'tags': [30],
            },
          ],
          'recentPages': <Object>[],
        }),
      ),
    );

    final ids = (await db.query(
      BookmarkTable.name,
    )).map((row) => row[BookmarkTable.columnId]);
    expect(ids, [100]);
    expect(
      (await db.query(TagTable.name)).map((row) => row[TagTable.columnId]),
      [30],
    );
    expect(await db.query(LastPageTable.name), isEmpty);
  });

  test('ayah tags survive an import under a tag of the same name', () async {
    await seed();
    await db.insert(AyahTagTable.name, {
      AyahTagTable.columnTagId: 4,
      AyahTagTable.columnSurahId: 1,
      AyahTagTable.columnAyahNumber: 2,
      AyahTagTable.columnPageNumber: 1,
      AyahTagTable.columnCreatedAt: 0,
    });
    await service.restore(
      const QuranBackup(tags: [BackupTag(id: 50, name: 'dua')]),
    );

    final rows = await db.query(AyahTagTable.name);
    expect(rows.map((row) => row[AyahTagTable.columnTagId]), [50]);
  });

  test('a bad value rolls the whole import back', () async {
    await seed();
    final before = (await service.read()).encode();

    await expectLater(
      service.restore(
        const QuranBackup(
          bookmarks: [BackupBookmark(id: 1, page: 9999, timestamp: t1)],
        ),
      ),
      throwsFormatException,
    );
    expect((await service.read()).encode(), before);

    // A failure inside the transaction — after the deletes ran — too: two
    // tags sharing one id break the primary key on the second insert.
    await expectLater(
      service.restore(
        const QuranBackup(
          tags: [
            BackupTag(id: 1, name: 'a'),
            BackupTag(id: 1, name: 'b'),
          ],
        ),
      ),
      throwsA(isA<DatabaseException>()),
    );
    expect((await service.read()).encode(), before);
  });

  test('decode rejects files that are not a backup', () {
    expect(() => QuranBackup.decode('not json'), throwsFormatException);
    expect(() => QuranBackup.decode('[1, 2]'), throwsFormatException);
    expect(() => QuranBackup.decode('{"name": "x"}'), throwsFormatException);
    expect(
      () => QuranBackup.decode('{"bookmarks": [{"id": "a", "page": 1}]}'),
      throwsFormatException,
    );
  });

  test('recent pages keep only the newest few', () async {
    final store = RecentPagesStore(db);
    for (var page = 1; page <= 5; page++) {
      await store.record(
        page,
        at: DateTime.fromMillisecondsSinceEpoch(page * 1000),
      );
    }
    await store.record(2, at: DateTime.fromMillisecondsSinceEpoch(9000));

    final pages = (await db.query(
      LastPageTable.name,
      orderBy: LastPageTable.orderByNewest,
    )).map((row) => row[LastPageTable.columnPage]);
    expect(pages, [2, 5, 4]);
  });

  Future<Map<String, List<Map<String, Object?>>>> appTables() async => {
    for (final entry in QuranBackupService.tableNames.entries)
      entry.key: await db.query(entry.value, orderBy: 'rowid'),
  };

  test('notes, hadith data, sessions and Tasbih come back too', () async {
    await seed();
    await seedAppData();
    final tablesBefore = await appTables();
    final file = await service.exportJson();

    // Wipe it all, and change the preferences behind the backup's back.
    for (final table in QuranBackupService.tableNames.values) {
      await db.delete(table);
    }
    await prefs.setString('tasbih.counters', '{}');
    await prefs.setInt('tasbih.lifetime_total', 999); // not in the backup
    await prefs.remove('adkar.favorites');
    await prefs.setString('theme_mode', 'light');

    final backup = QuranBackup.decode(await file.readAsString());
    expect(backup.hasAppData, isTrue);
    await service.restore(backup);

    expect(await appTables(), tablesBefore);
    expect(prefs.getString('tasbih.counters'), '{"a":{"count":33}}');
    expect(prefs.getStringList('adkar.favorites'), ['1', '7']);
    expect(prefs.getInt('last_read_page'), 42);
    expect(prefs.containsKey('tasbih.lifetime_total'), isFalse);
    // A setting is not user data: the backup neither saved nor restored it.
    expect(backup.preferences!.containsKey('theme_mode'), isFalse);
    expect(prefs.getString('theme_mode'), 'light');
  });

  test(
    'a plain Quran for Android file leaves the app\'s own data alone',
    () async {
      await seed();
      await seedAppData();
      final tablesBefore = await appTables();

      await service.restore(
        QuranBackup.decode(
          jsonEncode({
            // "Dua" comes back under a new id; the hadith tag must follow it.
            'tags': [
              {'id': 40, 'name': 'Dua'},
            ],
            'bookmarks': <Object>[],
            'recentPages': <Object>[],
          }),
        ),
      );

      final after = await appTables();
      for (final key in ['wordNotes', 'hadithNotes', 'hadithBookmarks']) {
        expect(after[key], tablesBefore[key], reason: key);
      }
      expect(after['readingSessions'], tablesBefore['readingSessions']);
      expect(after['hadithTags']!.single['tag_id'], 40);
      expect(after['hadithTags']!.single['hadith_key'], 'bukhari:1');
      expect(prefs.getString('tasbih.counters'), '{"a":{"count":33}}');
    },
  );

  test('a file cannot set preferences outside the user-data keys', () async {
    await prefs.setString('theme_mode', 'dark');
    await service.restore(
      QuranBackup.decode(
        jsonEncode({
          'tags': <Object>[],
          'preferences': {
            'theme_mode': {'type': 'string', 'value': 'light'},
            'tasbih.streak': {'type': 'int', 'value': 3},
          },
        }),
      ),
    );
    expect(prefs.getString('theme_mode'), 'dark');
    expect(prefs.getInt('tasbih.streak'), 3);
  });

  test('a preference with the wrong type is an invalid file', () {
    expect(
      () => QuranBackup.decode(
        jsonEncode({
          'tags': <Object>[],
          'preferences': {
            'tasbih.streak': {'type': 'int', 'value': 'three'},
          },
        }),
      ),
      throwsFormatException,
    );
  });
}
