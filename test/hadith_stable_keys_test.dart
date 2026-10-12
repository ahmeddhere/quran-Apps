// Stable hadith keys end to end: the keys and grade records in the real
// bundled assets/quran_app.db, the v14 user-database migration (with its
// pre-upgrade backup), and HadithUserDataReconciler keeping notes, tags,
// sessions and the last position on the right hadith — including after a
// simulated rebuild that renumbers every row.
//
// Outside `testWidgets` on purpose: sqflite does real I/O.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:quran_app/core/database/app_database.dart';
import 'package:quran_app/features/hadith/data/hadith_database_data_source.dart';
import 'package:quran_app/features/hadith/data/hadith_note_table.dart';
import 'package:quran_app/features/hadith/data/hadith_progress_repository_impl.dart';
import 'package:quran_app/features/hadith/data/hadith_repository_impl.dart';
import 'package:quran_app/features/hadith/data/hadith_user_data_reconciler.dart';
import 'package:quran_app/features/hadith/domain/hadith.dart';
import 'package:quran_app/features/hadith/domain/hadith_reading_position.dart';
import 'package:quran_app/features/hadith/domain/hadith_repository.dart';
import 'package:quran_app/features/sessions/data/reading_session_table.dart';
import 'package:quran_app/features/tags/data/hadith_tag_table.dart';
import 'package:quran_app/features/tags/data/tag_table.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'support/fake_hadith_repository.dart';

List<SchemaMigration> get _userMigrations => [
  ...TagTable.migrations,
  ...ReadingSessionTable.migrations,
  ...HadithNoteTable.migrations,
  ...HadithTagTable.migrations,
];

/// The same migrations, cut off at [version] — an install that predates
/// hadith keys.
List<SchemaMigration> _migrationsUpTo(int version) => [
  for (final m in _userMigrations)
    if (m.version <= version) m,
];

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Database hadithDb;
  late HadithRepositoryImpl repository;

  setUpAll(() async {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    hadithDb = await databaseFactory.openDatabase(
      File('assets/quran_app.db').absolute.path,
      options: OpenDatabaseOptions(readOnly: true),
    );
    repository = HadithRepositoryImpl(HadithDatabaseDataSource(hadithDb));
  });

  tearDownAll(() async => hadithDb.close());

  group('bundled hadith.db', () {
    test('every hadith has a unique, non-empty hadith_key', () async {
      final rows = await hadithDb.rawQuery(
        'SELECT count(*) AS n, count(DISTINCT hadith_key) AS d, '
        "sum(hadith_key IS NULL OR hadith_key = '') AS missing FROM hadith",
      );
      expect(rows.first['missing'], 0);
      expect(rows.first['d'], rows.first['n']);
    });

    test('keys are sunnah.com permalinks, in all nine books', () async {
      final keys = await repository.getHadithsByKeys([
        'bukhari:1',
        'bukhari:402b',
        'muslim:8a',
        'abudawud:1',
        'tirmidhi:1',
        'nasai:1',
        'ibnmajah:1',
        'ahmad:1',
        'malik:book1,hadith1',
        'darimi:book0,hadith1',
      ]);
      expect(keys, hasLength(10));
      expect(keys['bukhari:402b']!.reference, 'Sahih al-Bukhari 402b');
      expect(keys['muslim:8a']!.reference, 'Sahih Muslim 8a');
      expect(
        keys.values.map((h) => h.bookId).toSet(),
        hasLength(9),
        reason: 'one per book',
      );
    });

    test(
      'a reference sunnah.com prints for two hadith gets two keys',
      () async {
        final rows = await hadithDb.query(
          'hadith',
          columns: ['id', 'hadith_key'],
          where: 'reference = ?',
          whereArgs: ['Sunan Ibn Majah 1928'],
        );
        expect(rows, hasLength(2));
        expect(rows[0]['hadith_key'], isNot(rows[1]['hadith_key']));
      },
    );

    test('ids and keys resolve to each other both ways', () async {
      final byId = await repository.getHadithsByIds([1, 100, 40812]);
      final byKey = await repository.getHadithsByKeys(
        byId.values.map((h) => h.hadithKey!),
      );
      for (final hadith in byId.values) {
        expect(byKey[hadith.hadithKey]!.id, hadith.id);
      }
    });

    test(
      'the id numbering is epoch 1 — the one pre-key releases saved',
      () async {
        expect(await repository.getIdEpoch(), HadithRepository.legacyIdEpoch);
      },
    );

    test('hadith_grades: one record per stored grade, verbatim, with grader '
        'and source; none for the ungraded books', () async {
      final counts = await hadithDb.rawQuery('''
        SELECT (SELECT count(*) FROM hadith WHERE grade IS NOT NULL) AS graded,
               (SELECT count(*) FROM hadith_grades) AS records,
               (SELECT count(*) FROM hadith_grades g JOIN hadith h
                  ON h.id = g.hadith_id WHERE g.raw != h.grade) AS mismatched,
               (SELECT count(*) FROM hadith_grades WHERE grader IS NULL) AS anonymous
      ''');
      expect(counts.first['records'], counts.first['graded']);
      expect(counts.first['mismatched'], 0);
      expect(counts.first['anonymous'], 0);

      final bukhari1 = (await repository.getHadithsByKeys([
        'bukhari:1',
      ])).values.single;
      expect(await repository.getGrades(bukhari1), isEmpty);

      final abuDawud1 = (await repository.getHadithsByKeys([
        'abudawud:1',
      ])).values.single;
      final grades = await repository.getGrades(abuDawud1);
      expect(grades, hasLength(1));
      expect(grades.single.hadithId, abuDawud1.id);
      expect(grades.single.grader, 'Al-Albani');
      expect(grades.single.source, 'sunnah.com');
      expect(abuDawud1.grade, startsWith(grades.single.grade));
    });
  });

  group('user database v14', () {
    late Directory tempDir;
    setUp(() async {
      tempDir = await Directory.systemTemp.createTemp('hadith_keys_test');
    });
    tearDown(() => tempDir.deleteSync(recursive: true));

    test(
      'upgrading from v13 backs the file up first and keeps every row',
      () async {
        final path = p.join(tempDir.path, 'quran_user.db');
        final v13 = await AppDatabase.open(
          migrations: _migrationsUpTo(13),
          path: path,
        );
        await v13.insert(HadithNoteTable.name, {
          'hadith_id': 100,
          'text': 'old note',
          'created_at': 1,
          'updated_at': 1,
        });
        await v13.close();

        final v14 = await AppDatabase.open(
          migrations: _userMigrations,
          path: path,
        );
        // The newest declared step (v14 added the keys; later steps may
        // follow — v15/v16 belong to reading sessions).
        expect(
          await v14.getVersion(),
          _userMigrations.map((m) => m.version).reduce((a, b) => a > b ? a : b),
        );
        final notes = await v14.query(HadithNoteTable.name);
        expect(notes.single['text'], 'old note');
        expect(notes.single['hadith_id'], 100);
        expect(notes.single['hadith_key'], isNull);
        for (final table in [
          HadithNoteTable.name,
          HadithTagTable.name,
          ReadingSessionTable.name,
        ]) {
          final columns = await v14.rawQuery('PRAGMA table_info($table)');
          expect(columns.map((c) => c['name']), contains('hadith_key'));
        }
        await v14.close();

        final backup = File('$path.v13.bak');
        expect(backup.existsSync(), isTrue);
        final restored = await databaseFactory.openDatabase(
          backup.path,
          options: OpenDatabaseOptions(readOnly: true),
        );
        expect(await restored.getVersion(), 13);
        expect(
          (await restored.query(HadithNoteTable.name)).single['text'],
          'old note',
        );
        await restored.close();
      },
    );
  });

  group('HadithUserDataReconciler', () {
    late Directory tempDir;
    late Database userDb;
    late SharedPreferences prefs;
    late HadithProgressRepositoryImpl progress;

    setUp(() async {
      tempDir = await Directory.systemTemp.createTemp('hadith_reconcile_test');
      userDb = await AppDatabase.open(
        migrations: _userMigrations,
        path: p.join(tempDir.path, 'user.db'),
      );
      SharedPreferences.setMockInitialValues({});
      prefs = await SharedPreferences.getInstance();
      progress = HadithProgressRepositoryImpl(prefs);
      await userDb.insert(TagTable.name, {
        'id': 1,
        'name': 'study',
        'created_at': 1,
      });
    });

    tearDown(() async {
      await userDb.close();
      tempDir.deleteSync(recursive: true);
    });

    Future<void> insertSession(int hadithId, {String? key}) =>
        userDb.insert(ReadingSessionTable.name, {
          'id': 's1',
          'title': 'Session',
          'last_surah': 1,
          'last_ayah': 1,
          'last_page': 1,
          'reading_mode': 'juz',
          'created_at': 1,
          'last_read_at': 1,
          'is_active': 1,
          'hadith_book_id': 999,
          'hadith_chapter_id': 999,
          'hadith_id': hadithId,
          'hadith_key': key,
        });

    test(
      'backfills pre-v14 rows from their id, with the real hadith.db',
      () async {
        final target = (await repository.getHadithsByKeys([
          'muslim:8a',
        ])).values.single;
        await userDb.insert(HadithNoteTable.name, {
          'hadith_id': target.id,
          'text': 'n',
          'created_at': 1,
          'updated_at': 1,
        });
        await userDb.insert(HadithTagTable.name, {
          'tag_id': 1,
          'hadith_id': target.id,
          'created_at': 1,
        });
        await insertSession(target.id);
        await prefs.setString(
          HadithProgressRepositoryImpl.lastHadithKey,
          '${target.bookId}:${target.chapterId}:${target.id}',
        );

        final report = await HadithUserDataReconciler(
          userDb: userDb,
          hadith: repository,
          progress: progress,
        ).run();

        expect(report.totalUnmapped, 0);
        for (final table in [
          HadithNoteTable.name,
          HadithTagTable.name,
          ReadingSessionTable.name,
        ]) {
          final row = (await userDb.query(table)).single;
          expect(row['hadith_key'], 'muslim:8a', reason: table);
          expect(row['hadith_id'], target.id, reason: table);
        }
        // The session's book/chapter are corrected from the key too.
        final session = (await userDb.query(ReadingSessionTable.name)).single;
        expect(session['hadith_book_id'], target.bookId);
        expect(session['hadith_chapter_id'], target.chapterId);
        final position = (await progress.getLastPosition())!;
        expect(position.hadithKey, 'muslim:8a');
        expect(position.hadithId, target.id);

        // Running again changes nothing.
        final again = await HadithUserDataReconciler(
          userDb: userDb,
          hadith: repository,
          progress: progress,
        ).run();
        expect(again.backfilled.values.every((n) => n == 0), isTrue);
        expect(again.repointed.values.every((n) => n == 0), isTrue);
      },
    );

    test('after a rebuild renumbers every row, keyed data follows its '
        'hadith to the new id', () async {
      // The same hadith, renumbered by a rebuild (old ids 100/101 → 7/5).
      const renumbered = [
        Hadith(
          id: 7,
          bookId: 2,
          chapterId: 20,
          hadithNumber: 8,
          reference: 'Sahih Muslim 8a',
          inBookReference: null,
          narrator: null,
          arabicText: 'a',
          translationText: null,
          grade: null,
          hadithKey: 'muslim:8a',
        ),
        Hadith(
          id: 5,
          bookId: 2,
          chapterId: 20,
          hadithNumber: 8,
          reference: 'Sahih Muslim 8b',
          inBookReference: null,
          narrator: null,
          arabicText: 'b',
          translationText: null,
          grade: null,
          hadithKey: 'muslim:8b',
        ),
      ];
      final rebuilt = FakeHadithRepository(hadiths: renumbered)..idEpoch = 2;

      await userDb.insert(HadithNoteTable.name, {
        'hadith_id': 100,
        'hadith_key': 'muslim:8a',
        'text': 'on 8a',
        'created_at': 1,
        'updated_at': 1,
      });
      await userDb.insert(HadithNoteTable.name, {
        'hadith_id': 101,
        'hadith_key': 'muslim:8b',
        'text': 'on 8b',
        'created_at': 1,
        'updated_at': 1,
      });
      await userDb.insert(HadithTagTable.name, {
        'tag_id': 1,
        'hadith_id': 100,
        'hadith_key': 'muslim:8a',
        'created_at': 1,
      });
      await insertSession(101, key: 'muslim:8b');
      await progress.savePosition(
        const HadithReadingPosition(
          bookId: 2,
          chapterId: 1,
          hadithId: 100,
          hadithKey: 'muslim:8a',
        ),
      );

      final report = await HadithUserDataReconciler(
        userDb: userDb,
        hadith: rebuilt,
        progress: progress,
      ).run();

      expect(report.totalUnmapped, 0);
      final notes = {
        for (final row in await userDb.query(HadithNoteTable.name))
          row['text']: row['hadith_id'],
      };
      expect(notes, {'on 8a': 7, 'on 8b': 5});
      expect((await userDb.query(HadithTagTable.name)).single['hadith_id'], 7);
      final session = (await userDb.query(ReadingSessionTable.name)).single;
      expect(session['hadith_id'], 5);
      expect(session['hadith_book_id'], 2);
      expect(session['hadith_chapter_id'], 20);
      final position = (await progress.getLastPosition())!;
      expect(position.hadithId, 7);
      expect(position.chapterId, 20);
    });

    test('once ids are renumbered, an unkeyed row is never guessed: it is '
        'left exactly as it was and reported', () async {
      final rebuilt = FakeHadithRepository(
        hadiths: const [
          Hadith(
            id: 100,
            bookId: 1,
            chapterId: 1,
            hadithNumber: 1,
            reference: 'x',
            inBookReference: null,
            narrator: null,
            arabicText: 'some other hadith now has id 100',
            translationText: null,
            grade: null,
            hadithKey: 'bukhari:1',
          ),
        ],
      )..idEpoch = 2;
      await userDb.insert(HadithNoteTable.name, {
        'hadith_id': 100,
        'text': 'legacy',
        'created_at': 1,
        'updated_at': 1,
      });
      await prefs.setString(
        HadithProgressRepositoryImpl.lastHadithKey,
        '1:1:100',
      );

      final report = await HadithUserDataReconciler(
        userDb: userDb,
        hadith: rebuilt,
        progress: progress,
      ).run();

      final row = (await userDb.query(HadithNoteTable.name)).single;
      expect(row['hadith_key'], isNull);
      expect(row['hadith_id'], 100);
      expect(row['text'], 'legacy');
      expect(report.unmapped[HadithNoteTable.name], 1);
      expect(report.unmapped[HadithUserDataReconciler.progressStore], 1);
      expect(
        prefs.getString(HadithProgressRepositoryImpl.lastHadithKey),
        '1:1:100',
      );
    });

    test('a key the database no longer has is kept, not deleted', () async {
      await userDb.insert(HadithNoteTable.name, {
        'hadith_id': 3,
        'hadith_key': 'bukhari:999999',
        'text': 'orphan',
        'created_at': 1,
        'updated_at': 1,
      });
      final report = await HadithUserDataReconciler(
        userDb: userDb,
        hadith: repository,
        progress: progress,
      ).run();
      final row = (await userDb.query(HadithNoteTable.name)).single;
      expect(row['text'], 'orphan');
      expect(row['hadith_id'], 3);
      expect(report.unmapped[HadithNoteTable.name], 1);
    });
  });

  group('last position storage', () {
    test('reads the pre-key "book:chapter:id" and the keyed form, whose '
        'key itself contains ":"', () async {
      SharedPreferences.setMockInitialValues({
        HadithProgressRepositoryImpl.lastHadithKey: '2:20:7',
      });
      final repo = HadithProgressRepositoryImpl(
        await SharedPreferences.getInstance(),
      );
      final old = (await repo.getLastPosition())!;
      expect(old.hadithId, 7);
      expect(old.hadithKey, isNull);

      await repo.savePosition(
        const HadithReadingPosition(
          bookId: 2,
          chapterId: 20,
          hadithId: 7,
          hadithKey: 'malik:book16,hadith525@book16,hadith525#2',
        ),
      );
      final keyed = (await repo.getLastPosition())!;
      expect(keyed.hadithId, 7);
      expect(keyed.hadithKey, 'malik:book16,hadith525@book16,hadith525#2');
    });
  });
}
