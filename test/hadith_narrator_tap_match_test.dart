// Tapping a narrator's name in the hadith text opens that narrator's
// profile (`HadithPage._openNarratorInfo`): the tapped run is matched to the
// hadith's own chain. Checked here against the real bundled data, so a
// tapped name finds its narrator in practice, not only in a fixture.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:quran_app/core/utils/arabic_text.dart';
import 'package:quran_app/features/hadith/data/hadith_database_data_source.dart';
import 'package:quran_app/features/hadith/data/hadith_repository_impl.dart';
import 'package:quran_app/features/hadith/presentation/isnad_parser.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'a tapped narrator in Sahih al-Bukhari resolves to one chain link',
    () async {
      sqfliteFfiInit();
      databaseFactory = databaseFactoryFfi;
      final db = await databaseFactory.openDatabase(
        File('assets/quran_app.db').absolute.path,
        options: OpenDatabaseOptions(readOnly: true),
      );
      addTearDown(db.close);
      final repository = HadithRepositoryImpl(HadithDatabaseDataSource(db));

      final keys = [
        for (final row in await db.rawQuery(
          "SELECT hadith_key FROM hadith WHERE hadith_key LIKE 'bukhari:%' "
          'AND sanad_text IS NOT NULL ORDER BY id LIMIT 300',
        ))
          row['hadith_key']! as String,
      ];
      var tapped = 0;
      var resolved = 0;
      // A name two different narrators of the chain share: no profile
      // rather than a guess. Unmatched runs are the parser's non-names
      // (the Prophet ﷺ, matn fragments) and rightly open none.
      var ambiguous = 0;
      for (final hadith in (await repository.getHadithsByKeys(keys)).values) {
        final chain = await repository.getChain(hadith);
        if (chain.isEmpty) continue;
        for (final segment in buildHadithSegments(hadith)) {
          if (segment.type == IsnadSegmentType.matn) continue;
          tapped++;
          final text = ArabicText.normalize(segment.text);
          var found = {
            for (final l in chain)
              if (ArabicText.normalize(l.nameAsWritten ?? '') == text)
                l.narratorId,
          };
          if (found.length != 1) {
            found = {
              for (final l in chain)
                if (l.nameAsWritten case final w?
                    when ArabicText.normalize(w).isNotEmpty &&
                        text.contains(ArabicText.normalize(w)))
                  l.narratorId,
            };
          }
          if (found.length == 1) {
            resolved++;
          } else if (found.length > 1) {
            ambiguous++;
          }
        }
      }
      // ignore: avoid_print
      print(
        'tapped runs: $tapped, resolved to a profile: $resolved, '
        'ambiguous: $ambiguous',
      );
      expect(resolved / tapped, greaterThan(0.75));
      expect(ambiguous / tapped, lessThan(0.03));
    },
  );
}
