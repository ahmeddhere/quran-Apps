// The Hadith reading page's scholarly data — chain, narrator profiles,
// gradings, related narrations — read through the real repository from the
// real bundled assets/quran_app.db, built from the Books9 edition by
// tool/build_hadith_db_books9.py.
//
// Outside `testWidgets` on purpose, like hadith_metadata_test.dart: sqflite
// does real I/O a FakeAsync zone would never let complete.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:quran_app/core/utils/arabic_text.dart';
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
        expect(chain.first.nameAsWritten, 'سُلَيْمَانُ بْنُ حَرْبٍ');
        expect(chain.first.displayName, 'سليمان بن حرب الواشحي');
        expect(chain.last.displayName, 'أنس بن مالك الأنصاري');
        for (final link in chain) {
          expect(link.profile, isNotNull);
          expect(link.profile!.narratorId, link.narratorId);
        }
        // Anas is a Companion: Ibn Hajar's first طبقة.
        expect(chain.last.profile!.generation, 1);
        expect(chain.last.profile!.isCompanion, isTrue);
        expect(chain.first.profile!.isCompanion, isFalse);
      },
    );

    test(
      'every chain is 1..n with no gap, and every link has a profile',
      () async {
        final gaps = await db.rawQuery(
          'SELECT count(*) AS bad FROM (SELECT hadith_id FROM hadith_chain '
          'GROUP BY hadith_id HAVING min(position) != 1 '
          'OR max(position) != count(*))',
        );
        expect(gaps.first['bad'], 0);
        final orphans = await db.rawQuery(
          'SELECT count(*) AS bad FROM hadith_chain c LEFT JOIN '
          'hadith_narrators n USING (narrator_id) WHERE n.narrator_id IS NULL',
        );
        expect(orphans.first['bad'], 0);
      },
    );

    test('Muwatta Malik and Musnad Ahmad now have chains too', () async {
      for (final key in ['malik:1', 'ahmad:1']) {
        expect(await repository.getChain(await byKey(key)), isNotEmpty);
      }
    });

    test("a narrator's profile and critics, from the edition", () async {
      final profile = await repository.getNarrator(5533);
      expect(profile!.name, 'قتيبة بن سعيد الحافظ');
      expect(profile.reliabilityLabel, 'ثقة ثبت');
      expect(profile.reliabilityTier, 1);
      expect(profile.generation, 10);
      expect(profile.deathYear, '240');
      final opinions = await repository.getCriticOpinions(5533);
      expect(opinions, hasLength(13));
      expect(opinions.first.critic, 'يحيى بن معين');
    });
  });

  group('related narrations', () {
    test('each related hadith opens an existing row, never itself', () async {
      final hadith = await byKey('bukhari:1');
      final related = await repository.getRelatedHadiths(hadith);

      expect(related, isNotEmpty);
      final ids = <int>{};
      for (final r in related) {
        final row = r.hadith!;
        expect(row.id, isNot(hadith.id));
        expect(ids.add(row.id), isTrue, reason: 'listed once');
        expect((await byKey(row.hadithKey!)).id, row.id);
        expect(r.reference, row.reference);
      }
    });

    test('the kind agrees with the Companions of both chains', () async {
      final hadith = await byKey('nasai:1');
      Set<int> companionsOf(List<HadithChainLink> chain) => {
        for (final l in chain)
          if (l.profile?.isCompanion ?? false) l.narratorId,
      };
      final own = companionsOf(await repository.getChain(hadith));
      final related = await repository.getRelatedHadiths(hadith);
      expect(
        related.map((r) => r.kind).toSet(),
        containsAll([
          RelatedNarrationKind.mutabaah,
          RelatedNarrationKind.shahid,
        ]),
      );
      for (final r in related.where(
        (r) => r.kind == RelatedNarrationKind.mutabaah,
      )) {
        final theirs = companionsOf(await repository.getChain(r.hadith!));
        expect(
          theirs.intersection(own),
          isNotEmpty,
          reason: '${r.reference} shares a Companion',
        );
      }
    });
  });

  group('markup', () {
    test("Jami` at-Tirmidhi 1: the compiler's words follow the matn", () async {
      final hadith = await byKey('tirmidhi:1');
      final markup = (await repository.getMarkup(hadith))!;
      final tail = markup.slice(markup.tail);
      // Compared undiacritized: the edition orders shadda and vowel its own
      // way.
      String bare(String? s) => ArabicText.normalize(s ?? '');
      expect(bare(tail), startsWith(bare('هذا الحديث أصح شيء في هذا الباب')));
      expect(splitCompilerRemark(tail, 'tirmidhi').compilerRemark, tail);
      expect(
        bare(fiAlBabSentence(tail)),
        bare('وفي الباب عن أبي المليح عن أبيه، وأبي هريرة، وأنس'),
      );
    });

    test('the sharh is the one printed under the hadith', () async {
      final sharh = await repository.getSharh(await byKey('nasai:1'));
      expect(sharh, contains('وإذا استيقظ أحدكم من نومه'));
      expect(await repository.getSharh(await byKey('darimi:1')), isNull);
    });
  });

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
