// Hadith bookmarks (against a real SQLite database, as the note store's
// test does) and the Hadith search history (over SharedPreferences): both
// must survive a restart, i.e. a fresh object over the same storage.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:quran_app/core/database/app_database.dart';
import 'package:quran_app/features/hadith/data/hadith_bookmark_repository_impl.dart';
import 'package:quran_app/features/hadith/data/hadith_bookmark_table.dart';
import 'package:quran_app/features/hadith/data/hadith_search_history.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('HadithBookmarkRepositoryImpl', () {
    setUpAll(() {
      sqfliteFfiInit();
      databaseFactory = databaseFactoryFfi;
    });

    late Directory tempDir;
    late Database db;
    late String path;

    setUp(() async {
      tempDir = await Directory.systemTemp.createTemp('quran_hadith_bm_test');
      path = p.join(tempDir.path, 'user.db');
      db = await AppDatabase.open(
        migrations: [...HadithBookmarkTable.migrations],
        path: path,
      );
    });

    tearDown(() async {
      if (db.isOpen) await db.close();
      tempDir.deleteSync(recursive: true);
    });

    test('adds, lists newest first, keeps one per hadith, removes', () async {
      final repo = HadithBookmarkRepositoryImpl(db);
      expect(await repo.getBookmarks(), isEmpty);

      await repo.addBookmark(hadithId: 10, hadithKey: 'bukhari:1');
      await Future<void>.delayed(const Duration(milliseconds: 5));
      await repo.addBookmark(hadithId: 20, hadithKey: 'bukhari:2');
      await repo.addBookmark(hadithId: 10, hadithKey: 'bukhari:1');

      expect((await repo.getBookmarks()).map((b) => b.hadithId), [20, 10]);
      expect(await repo.removeBookmark(10), isTrue);
      expect(await repo.removeBookmark(10), isFalse);
      expect((await repo.getBookmarks()).map((b) => b.hadithId), [20]);
    });

    test('bookmarks are still there after the database is reopened', () async {
      await HadithBookmarkRepositoryImpl(db).addBookmark(hadithId: 7);
      await db.close();
      db = await AppDatabase.open(
        migrations: [...HadithBookmarkTable.migrations],
        path: path,
      );
      expect(
        (await HadithBookmarkRepositoryImpl(db).getBookmarks()).single.hadithId,
        7,
      );
    });

    test('stores the stable hadith key the reconciler re-points by', () async {
      await HadithBookmarkRepositoryImpl(
        db,
      ).addBookmark(hadithId: 3, hadithKey: 'muslim:5');
      final row = (await db.query(HadithBookmarkTable.name)).single;
      expect(row['hadith_key'], 'muslim:5');
      expect(row['hadith_id'], 3);
    });
  });

  group('HadithSearchHistory', () {
    setUp(() => SharedPreferences.setMockInitialValues({}));

    test('newest first, no duplicates, capped', () async {
      final history = HadithSearchHistory(
        await SharedPreferences.getInstance(),
      );
      history
        ..add('الصلاة')
        ..add('  الصيام  ')
        ..add('الصلاة');
      expect(history.entries, ['الصلاة', 'الصيام']);

      for (var i = 0; i < 30; i++) {
        history.add('q$i');
      }
      expect(history.entries.length, HadithSearchHistory.maxEntries);
      expect(history.entries.first, 'q29');
    });

    test('ignores empty searches; remove and clear', () async {
      final history = HadithSearchHistory(
        await SharedPreferences.getInstance(),
      );
      history
        ..add('   ')
        ..add('a')
        ..add('b');
      expect(history.entries, ['b', 'a']);
      history.remove('b');
      expect(history.entries, ['a']);
      history.clear();
      expect(history.entries, isEmpty);
    });

    test('survives a restart', () async {
      final prefs = await SharedPreferences.getInstance();
      HadithSearchHistory(prefs)
        ..add('one')
        ..add('two');
      await Future<void>.delayed(Duration.zero);
      expect(HadithSearchHistory(prefs).entries, ['two', 'one']);
    });
  });
}
