// The twelve books of assets/quran_app.db open one section at a time, each
// with a contents list and readable text — exercised against the real bundled
// database, outside `testWidgets` because sqflite does real I/O.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:quran_app/features/fiqh/data/fiqh_db_book.dart';
import 'package:quran_app/features/fiqh/domain/fiqh_book.dart';
import 'package:quran_app/features/fiqh/domain/fiqh_text.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Database db;

  setUpAll(() async {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    db = await databaseFactory.openDatabase(
      File('assets/quran_app.db').absolute.path,
      options: OpenDatabaseOptions(readOnly: true),
    );
  });

  tearDownAll(() async => db.close());

  const keys = {
    '01_fath_al_qarib_al_mujib': 16,
    '01_minhaj_al_talibin': 100,
    '01_tuhfat_al_muhtaj': 100,
    '02_al_yaqut_al_nafis': 50,
    '02_kanz_al_raghibin': 300,
    '02_muqaddima_hadramiyya': 50,
    '02_rawdat_al_talibin': 100,
    '03_al_majmu_sharh_al_muhadhdhab': 100,
    '03_matn_abi_shuja': 16,
    '03_mughni_al_muhtaj': 100,
    '03_umdat_al_salik': 60,
    '04_kifayat_al_akhyar': 100,
  };

  for (final MapEntry(:key, value: atLeast) in keys.entries) {
    test('$key has a contents list and readable text', () async {
      final book = await FiqhDbBook.open(db, key);

      expect(book.entries.length, greaterThanOrEqualTo(atLeast));
      expect(book.entries.every((e) => e.title.isNotEmpty), isTrue);
      // A "كتاب" with no text of its own is an empty heading; the parts
      // under it carry the text.
      final sampled = [book.entries.length ~/ 2, book.entries.length - 1];
      for (final index in sampled) {
        final blocks = await book.blocks(index);
        expect(blocks, isNotEmpty, reason: '$key #$index');
        expect(blocks.first.kind, FiqhBlockKind.paragraph);
      }
    });
  }

  test('Fath al-Qarib opens on the first kitab, Tahara', () async {
    final book = await FiqhDbBook.open(db, '01_fath_al_qarib_al_mujib');

    expect(book.entries.first.title, 'كتاب أحكام الطهارة');
    expect(book.entries.first.labelled, isFalse);
  });

  // The contents list shows book-level headings only: every row is a head,
  // and every باب and فصل sits under one. Al-Yaqut has no "كتاب": its
  // chapters are the heads.
  for (final key in keys.keys) {
    test('$key lists only book-level headings on its contents', () async {
      final book = await FiqhDbBook.open(db, key);
      final groups = FiqhGroup.of(book.entries);

      for (final group in groups) {
        final head = book.entries[group.start];
        expect(head.isHead, isTrue, reason: '$key: "${head.title}"');
        // Al-Muqaddima alone names two book-level chapters "باب".
        if (!key.contains('muqaddima')) {
          expect(head.title, isNot(startsWith('باب')), reason: key);
        }
        expect(head.title, isNot(startsWith('فصل')), reason: key);
        // A heading with nothing under it must have text of its own.
        if (group.partsStart(book.entries) == group.end) {
          expect(await book.blocks(group.start), isNotEmpty, reason: key);
        }
      }
      expect(groups.fold<int>(0, (n, g) => n + g.length), book.entries.length);
    });
  }

  test('Rawda and al-Majmu open on Kitab al-Tahara with its abwab', () async {
    for (final key in [
      '02_rawdat_al_talibin',
      '03_al_majmu_sharh_al_muhadhdhab',
    ]) {
      final book = await FiqhDbBook.open(db, key);
      final first = FiqhGroup.of(book.entries).first;

      expect(book.entries[first.start].title, 'كتاب الطهارة', reason: key);
      final parts = book.entries.sublist(first.start + 1, first.end);
      expect(
        parts.where((e) => e.title.startsWith('باب ')).length,
        greaterThan(5),
        reason: key,
      );
      // No bare "باب" left without its name.
      expect(book.entries.where((e) => e.title == 'باب'), isEmpty, reason: key);
    }
  });

  test('al-Muqaddima keeps Salat and Jana\'iz as their own chapters', () async {
    final book = await FiqhDbBook.open(db, '02_muqaddima_hadramiyya');
    final heads = [
      for (final g in FiqhGroup.of(book.entries)) book.entries[g.start].title,
    ];

    expect(heads, hasLength(6));
    expect(heads, containsAll(['باب الصلاة', 'باب الجنائز']));
  });

  test('groups: a kitab holds its parts, loose entries stand alone', () {
    const kitab = FiqhEntry('كتاب أ', labelled: false, isHead: true);
    const part = FiqhEntry('باب ب', labelled: false);
    const fasl = FiqhEntry('ج', labelled: true);

    List<(int, int)> spans(List<FiqhEntry> entries) => [
      for (final g in FiqhGroup.of(entries)) (g.start, g.end),
    ];

    // Entries before the first kitab are their own groups.
    expect(spans([part, fasl, kitab, part, fasl]), [(0, 1), (1, 2), (2, 5)]);
    // The same kitab listed twice in a row is one group.
    expect(spans([kitab, kitab, part, kitab]), [(0, 3), (3, 4)]);
    // No kitab at all: every entry is a row of its own.
    expect(spans([fasl, fasl, fasl]), [(0, 1), (1, 2), (2, 3)]);
  });

  test('Fath al-Qarib lists 16 kitabs, each with its fasls under it', () async {
    final book = await FiqhDbBook.open(db, '01_fath_al_qarib_al_mujib');
    final groups = FiqhGroup.of(book.entries);

    expect(groups, hasLength(16));
    expect(book.entries[groups.first.start].title, 'كتاب أحكام الطهارة');
    expect(groups.first.length, greaterThan(1));
    expect(groups.fold<int>(0, (n, g) => n + g.length), book.entries.length);
  });
}
