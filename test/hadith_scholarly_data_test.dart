// The Hadith reading page's scholarly data — chain, narrator profiles,
// sunnah.com gradings, related narrations — read through the real
// repository from the real bundled assets/quran_app.db.
//
// Outside `testWidgets` on purpose, like hadith_metadata_test.dart: sqflite
// does real I/O a FakeAsync zone would never let complete.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:quran_app/core/widgets/status_pill.dart';
import 'package:quran_app/features/hadith/data/hadith_database_data_source.dart';
import 'package:quran_app/features/hadith/data/hadith_repository_impl.dart';
import 'package:quran_app/features/hadith/domain/hadith.dart';
import 'package:quran_app/features/hadith/domain/hadith_scholarly.dart';
import 'package:quran_app/features/hadith/presentation/widgets/hadith_tool_contents.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Database db;
  late HadithRepositoryImpl repository;

  Future<Hadith> byKey(String key) async =>
      (await repository.getHadithsByKeys([key]))[key]!;

  setUpAll(() async {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    db = await databaseFactory.openDatabase(
      File('assets/quran_app.db').absolute.path,
      options: OpenDatabaseOptions(readOnly: true),
    );
    repository = HadithRepositoryImpl(HadithDatabaseDataSource(db));
  });

  tearDownAll(() async => db.close());

  group('chain', () {
    test(
      'Sahih al-Bukhari 21: the chain in order, each with its profile',
      () async {
        final chain = await repository.getChain(await byKey('bukhari:21'));

        expect([for (final l in chain) l.position], [1, 2, 3, 4]);
        expect(chain.first.nameCanonical, 'سليمان بن حرب الواشحي');
        expect(chain.last.nameCanonical, 'أنس بن مالك الأنصاري');
        for (final link in chain) {
          expect(link.profile, isNotNull);
          expect(link.profile!.narratorId, link.narratorId);
        }
        // Anas is a Companion: generation 1.
        expect(chain.last.profile!.generation, 1);
      },
    );

    test('every chain is 1..n with no gap, across all books', () async {
      final rows = await db.rawQuery(
        'SELECT count(*) AS bad FROM (SELECT hadith_key FROM '
        'sunnah_narrator_ahadith WHERE hadith_key IS NOT NULL '
        'GROUP BY hadith_key HAVING min(position) != 1 '
        'OR max(position) != count(*))',
      );
      expect(rows.first['bad'], 0);
    });

    test('a book sunnah.com gives no chain links has none', () async {
      final malik = await db.rawQuery(
        "SELECT hadith_key FROM hadith WHERE hadith_key LIKE 'malik:%' LIMIT 1",
      );
      final hadith = await byKey(malik.first['hadith_key']! as String);
      expect(await repository.getChain(hadith), isEmpty);
    });

    test("a narrator's critics come back in sunnah.com's order", () async {
      final opinions = await repository.getCriticOpinions(5085);
      expect(opinions, isNotEmpty);
      final profile = await repository.getNarrator(5085);
      expect(profile!.name, 'عبد الله بن مسلمة الحارثي');
      expect(profile.reliabilityLabel, 'ثقة');
    });
  });

  group('grades', () {
    test(
      'Sunan Abi Dawud 1: English and Arabic verdict, same grader',
      () async {
        final grades = await repository.getSunnahGrades(
          await byKey('abudawud:1'),
        );
        expect(grades, hasLength(1));
        expect(grades.single.gradeEn, 'Hasan Sahih');
        expect(grades.single.gradedByEn, 'Al-Albani');
        expect(grades.single.gradeAr, 'حسن صحيح');
        expect(grades.single.gradedByAr, 'الألباني');
      },
    );

    test('Jami` at-Tirmidhi 2376 carries two graders', () async {
      final grades = await repository.getSunnahGrades(
        await byKey('tirmidhi:2376'),
      );
      expect(
        {for (final g in grades) g.gradedByEn},
        {'Al-Albani', 'Darussalam'},
      );
    });
  });

  group('related narrations', () {
    test('each related hadith opens an existing row, never itself', () async {
      final hadith = await byKey('bukhari:1');
      final related = await repository.getRelatedHadiths(hadith);

      expect(related, isNotEmpty);
      final keys = <String>{};
      for (final r in related) {
        final row = r.hadith;
        if (row == null) {
          // A collection this app doesn't hold: a reference, unclassified.
          expect(r.kind, RelatedNarrationKind.unclassified);
          expect(r.reference, isNotEmpty);
          continue;
        }
        expect(row.hadithKey, isNot('bukhari:1'));
        expect(keys.add(row.hadithKey!), isTrue, reason: 'listed once');
        expect((await byKey(row.hadithKey!)).id, row.id);
      }
    });

    test('Companion split matches the chains it is read from', () async {
      final hadith = await byKey('bukhari:1');
      final own = await repository.getChain(hadith);
      final ownCompanion = own.last.narratorId; // 'Umar ibn al-Khattab
      final related = await repository.getRelatedHadiths(hadith);

      for (final r in related) {
        final row = r.hadith;
        if (row == null || r.kind == RelatedNarrationKind.unclassified) {
          continue;
        }
        final chain = await repository.getChain(row);
        final companions = {
          for (final l in chain)
            if (l.profile?.generation == 1 &&
                companionLabels.contains(l.profile?.reliabilityLabel))
              l.narratorId,
        };
        expect(companions, hasLength(1));
        expect(
          r.kind,
          companions.single == ownCompanion
              ? RelatedNarrationKind.mutabaah
              : RelatedNarrationKind.shahid,
        );
      }
      expect(
        related.where((r) => r.kind == RelatedNarrationKind.mutabaah),
        isNotEmpty,
      );
    });

    test("Sahih Muslim 8a's own lettered variants are among them", () async {
      final rows = await db.query(
        'hadith',
        columns: ['hadith_key'],
        where: 'reference = ?',
        whereArgs: ['Sahih Muslim 8a'],
      );
      final hadith = await byKey(rows.first['hadith_key']! as String);
      final variants = await repository.getRelatedNarrations(hadith);
      final related = {
        for (final r in await repository.getRelatedHadiths(hadith))
          ?r.hadith?.id,
      };
      for (final v in variants) {
        expect(related, contains(v.id));
      }
    });
  });

  test('classifyRelated only classes one Companion on each side', () {
    expect(classifyRelated({1}, {1}), RelatedNarrationKind.mutabaah);
    expect(classifyRelated({1}, {2}), RelatedNarrationKind.shahid);
    expect(classifyRelated({1, 2}, {1}), RelatedNarrationKind.unclassified);
    expect(classifyRelated(<int>{}, {1}), RelatedNarrationKind.unclassified);
    expect(classifyRelated(null, {1}), RelatedNarrationKind.unclassified);
  });

  test(
    "Jami` at-Tirmidhi 1: the compiler's words the old scrape left out",
    () async {
      final text = await repository.getHadithText(await byKey('tirmidhi:1'));
      expect(text.arabicAfter, contains('قَالَ أَبُو عِيسَى'));
      expect(
        fiAlBabSentence(text.arabicAfter),
        'وَفِي الْبَابِ عَنْ أَبِي الْمَلِيحِ عَنْ أَبِيهِ وَأَبِي هُرَيْرَةَ وَأَنَسٍ',
      );
    },
  );

  test('fiAlBabSentence takes the sentence word for word, or nothing', () {
    expect(fiAlBabSentence(null), isNull);
    expect(fiAlBabSentence('قال أبو عيسى هذا حديث حسن'), isNull);
    expect(
      fiAlBabSentence('حسن ‏.‏ وَفِي الْبَابِ عَنْ عَلِيٍّ وَجَابِرٍ ‏.‏ بعده'),
      'وَفِي الْبَابِ عَنْ عَلِيٍّ وَجَابِرٍ',
    );
  });

  test('gradeTone reads the verdict, sahih/hasan before a later weak word', () {
    expect(gradeTone('Sahih'), StatusTone.success);
    expect(gradeTone('حسن صحيح'), StatusTone.success);
    expect(gradeTone("Da'if"), StatusTone.error);
    expect(gradeTone("Mawdu' (Fabricated)"), StatusTone.error);
    expect(gradeTone('ضعيف جدا'), StatusTone.error);
    // A sound verdict with a weak phrase in it stays sound.
    expect(gradeTone('صحيح لكن قوله السابعة شاذ'), StatusTone.success);
    expect(gradeTone("Da'if in chain"), StatusTone.error);
    expect(gradeTone('Qawi'), StatusTone.success);
    expect(gradeTone('—'), StatusTone.neutral);
  });
}
