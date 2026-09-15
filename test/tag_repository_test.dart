// The tag store, exercised against a real SQLite database rather than a
// stand-in: the schema, its unique constraints, its cascade delete, and the
// CRUD paths for both tables. See `bookmark_repository_test.dart` for why
// this runs outside `testWidgets`.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:quran_app/core/database/app_database.dart';
import 'package:quran_app/features/tags/data/ayah_tag_table.dart';
import 'package:quran_app/features/tags/data/tag_database_data_source.dart';
import 'package:quran_app/features/tags/data/tag_repository_impl.dart';
import 'package:quran_app/features/tags/data/tag_table.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  late Directory tempDir;
  late Database db;
  late TagDatabaseDataSource dataSource;
  late TagRepositoryImpl repository;

  String dbPath([String name = 'user.db']) => p.join(tempDir.path, name);

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('quran_tags_test');
    db = await AppDatabase.open(
      migrations: [...TagTable.migrations, ...AyahTagTable.migrations],
      path: dbPath(),
    );
    dataSource = TagDatabaseDataSource(db);
    repository = TagRepositoryImpl(dataSource);
  });

  tearDown(() async {
    if (db.isOpen) await db.close();
    tempDir.deleteSync(recursive: true);
  });

  // ---- schema -------------------------------------------------------------

  group('schema', () {
    test('is created at the latest declared version', () async {
      expect(await db.getVersion(), 2);
    });

    test('refuses a second tag with the same name, any case', () async {
      await repository.getOrCreateTag('tijabo');
      await expectLater(
        db.insert(TagTable.name, {
          TagTable.columnName: 'Tijabo',
          TagTable.columnCreatedAt: 0,
        }),
        throwsA(isA<DatabaseException>()),
      );
    });

    test('refuses a second link between the same ayah and tag', () async {
      final tag = await repository.getOrCreateTag('tijabo');
      Map<String, Object?> row() => {
        AyahTagTable.columnTagId: tag.id,
        AyahTagTable.columnSurahId: 2,
        AyahTagTable.columnAyahNumber: 255,
        AyahTagTable.columnPageNumber: 42,
        AyahTagTable.columnCreatedAt: 0,
      };

      await db.insert(AyahTagTable.name, row());
      await expectLater(
        db.insert(AyahTagTable.name, row()),
        throwsA(isA<DatabaseException>()),
      );
    });

    test('cascades: deleting a tag removes its ayah links', () async {
      final tag = await repository.getOrCreateTag('tijabo');
      await repository.tagAyah(
        tagId: tag.id!,
        surahId: 2,
        ayahNumber: 255,
        pageNumber: 42,
      );

      expect(await repository.deleteTag(tag.id!), isTrue);
      expect(
        await db.query(
          AyahTagTable.name,
          where: '${AyahTagTable.columnTagId} = ?',
          whereArgs: [tag.id],
        ),
        isEmpty,
      );
    });
  });

  // ---- tags -----------------------------------------------------------

  group('getOrCreateTag', () {
    test('creates a new tag on first use', () async {
      final tag = await repository.getOrCreateTag('tijabo');
      expect(tag.id, isNotNull);
      expect(tag.name, 'tijabo');
    });

    test('reuses the existing tag case-insensitively', () async {
      final first = await repository.getOrCreateTag('tijabo');
      final second = await repository.getOrCreateTag('Tijabo');

      expect(second.id, first.id);
      expect(await repository.getTags(), hasLength(1));
    });

    test('trims surrounding whitespace before matching', () async {
      final first = await repository.getOrCreateTag('tijabo');
      final second = await repository.getOrCreateTag('  tijabo  ');
      expect(second.id, first.id);
    });

    test('returns tags alphabetically, case-insensitively', () async {
      await repository.getOrCreateTag('zikr');
      await repository.getOrCreateTag('Adhkar');
      await repository.getOrCreateTag('bookmarked');

      expect(
        [for (final tag in await repository.getTags()) tag.name],
        ['Adhkar', 'bookmarked', 'zikr'],
      );
    });
  });

  group('deleteTag', () {
    test('removes the tag and reports that it did', () async {
      final tag = await repository.getOrCreateTag('tijabo');
      expect(await repository.deleteTag(tag.id!), isTrue);
      expect(await repository.getTags(), isEmpty);
    });

    test('deleting an unknown tag is a no-op, not a failure', () async {
      expect(await repository.deleteTag(999), isFalse);
    });
  });

  // ---- ayah links -----------------------------------------------------

  group('tagAyah / untagAyah', () {
    test('links an ayah to a tag', () async {
      final tag = await repository.getOrCreateTag('tijabo');
      final link = await repository.tagAyah(
        tagId: tag.id!,
        surahId: 2,
        ayahNumber: 255,
        pageNumber: 42,
      );

      expect(link.id, isNotNull);
      expect(await repository.getAyahsForTag(tag.id!), [link]);
    });

    test('tagging the same ayah twice is a safe no-op', () async {
      final tag = await repository.getOrCreateTag('tijabo');
      final first = await repository.tagAyah(
        tagId: tag.id!,
        surahId: 2,
        ayahNumber: 255,
        pageNumber: 42,
      );
      final second = await repository.tagAyah(
        tagId: tag.id!,
        surahId: 2,
        ayahNumber: 255,
        pageNumber: 42,
      );

      expect(second.id, first.id);
      expect(await repository.getAyahsForTag(tag.id!), hasLength(1));
    });

    test('a tag\'s ayahs come back ordered by page, 1 → 604', () async {
      final tag = await repository.getOrCreateTag('tijabo');

      // Tagged out of page order, and with an early page tagged last.
      await repository.tagAyah(
        tagId: tag.id!,
        surahId: 2,
        ayahNumber: 255,
        pageNumber: 42,
      );
      await repository.tagAyah(
        tagId: tag.id!,
        surahId: 114,
        ayahNumber: 1,
        pageNumber: 604,
      );
      await repository.tagAyah(
        tagId: tag.id!,
        surahId: 2,
        ayahNumber: 5,
        pageNumber: 2,
      );
      await repository.tagAyah(
        tagId: tag.id!,
        surahId: 1,
        ayahNumber: 1,
        pageNumber: 1,
      );

      final pages = [
        for (final ayah in await repository.getAyahsForTag(tag.id!))
          ayah.pageNumber,
      ];
      expect(pages, [1, 2, 42, 604]);
    });

    test('untagging removes the link and reports that it did', () async {
      final tag = await repository.getOrCreateTag('tijabo');
      await repository.tagAyah(
        tagId: tag.id!,
        surahId: 2,
        ayahNumber: 255,
        pageNumber: 42,
      );

      expect(
        await repository.untagAyah(tagId: tag.id!, surahId: 2, ayahNumber: 255),
        isTrue,
      );
      expect(await repository.getAyahsForTag(tag.id!), isEmpty);
    });

    test('untagging an ayah that was never tagged is a no-op', () async {
      final tag = await repository.getOrCreateTag('tijabo');
      expect(
        await repository.untagAyah(tagId: tag.id!, surahId: 2, ayahNumber: 255),
        isFalse,
      );
    });
  });

  group('getTagsForAyah', () {
    test('returns every tag the ayah carries', () async {
      final a = await repository.getOrCreateTag('tijabo');
      final b = await repository.getOrCreateTag('adhkar');
      final other = await repository.getOrCreateTag('unrelated');

      await repository.tagAyah(
        tagId: a.id!,
        surahId: 2,
        ayahNumber: 255,
        pageNumber: 42,
      );
      await repository.tagAyah(
        tagId: b.id!,
        surahId: 2,
        ayahNumber: 255,
        pageNumber: 42,
      );
      await repository.tagAyah(
        tagId: other.id!,
        surahId: 1,
        ayahNumber: 1,
        pageNumber: 1,
      );

      final tags = await repository.getTagsForAyah(2, 255);
      expect([for (final t in tags) t.name], ['adhkar', 'tijabo']);
    });

    test('is empty for an ayah with no tags', () async {
      expect(await repository.getTagsForAyah(2, 255), isEmpty);
    });
  });

  group('failures', () {
    test('a query against a closed database is reported, not leaked', () async {
      await db.close();
      await expectLater(
        repository.getTags(),
        throwsA(isA<AppDatabaseException>()),
      );
    });
  });
}
