import 'package:flutter_test/flutter_test.dart';
import 'package:quran_app/features/audio/data/everyayah_reciters.dart';
import 'package:quran_app/features/audio/data/gapless_reciters.dart';
import 'package:quran_app/features/audio/data/per_ayah_tafsir_reciters.dart';
import 'package:quran_app/features/audio/data/tafsir_timing_table.dart';
import 'package:quran_app/features/audio/data/timed_tafsir_reciters.dart';
import 'package:quran_app/features/audio/domain/reciter_names.dart';
import 'package:quran_app/features/audio/presentation/widgets/reciter_list_items.dart';
import 'package:quran_app/features/quran/presentation/quran_labels.dart';
import 'package:quran_app/l10n/app_localizations_ar.dart';
import 'package:quran_app/l10n/app_localizations_en.dart';
import 'package:quran_app/l10n/app_localizations_so.dart';

void main() {
  final ar = AppLocalizationsAr();
  final en = AppLocalizationsEn();
  final so = AppLocalizationsSo();

  final names = [
    for (final r in EveryAyahReciters.all) r.name,
    for (final r in GaplessReciters.all) r.name,
    for (final r in PerAyahTafsirReciters.all) r.reciter.name,
    TafsirReciterTable.abdiqaniCayniName,
    for (final r in TimedTafsirReciters.all) r.reciter.name,
  ];

  test('every reciter and Sheikh has an Arabic name', () {
    for (final name in names) {
      final arabic = reciterDisplayName(name, ar);
      expect(arabic, isNot(name), reason: '$name has no Arabic name');
      expect(arabic, matches(RegExp(r'^[؀-ۿ ]+$')), reason: name);
    }
  });

  test('English and Somali keep the catalog name', () {
    for (final name in names) {
      expect(reciterDisplayName(name, en), name);
      expect(reciterDisplayName(name, so), name);
    }
  });

  test('a search matches the Arabic name as well as the English one', () {
    expect(reciterSearchNames('Ali Jaber'), ['Ali Jaber', 'علي جابر']);
    expect(reciterSearchNames('Unknown Person'), ['Unknown Person']);
  });

  test('digits turn Arabic-Indic only for Arabic', () {
    expect(localizeDigits('الآية 258 · 1.5×', ar), 'الآية ٢٥٨ · ١.٥×');
    expect(localizeDigits('Ayah 258', en), 'Ayah 258');
    expect(localizeDigits('Ayah 258', so), 'Ayah 258');
  });

  test('an Arabic name gets a monogram without title or article', () {
    expect(initialsOf('عبد الرحمن السديس'), 'عس');
    expect(initialsOf('الشيخ عمر فاروق'), 'عف');
  });
}
