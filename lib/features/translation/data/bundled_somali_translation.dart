import 'package:sqflite/sqflite.dart';

import '../domain/translated_ayah.dart';
import '../domain/translation_edition.dart';

/// The one Somali translation the app offers: Mahmud Muhammad Abduh's, as
/// published by Quran Uni (https://quran-uni.com/mos-haf/translations/so).
///
/// Unlike every other edition — fetched from QuranEnc and cached per surah as it
/// is read — this one ships inside `assets/quran.db`'s `somali_translation`
/// table (built by `tool/build_somali_translation.py`), so all 114 surahs are
/// there from a fresh install with no network. `SomaliTranslationRepository`
/// routes the Somali edition key here and leaves the rest to QuranEnc.
class BundledSomaliTranslation {
  /// Edition key persisted as the reader's choice and matched in
  /// [SomaliTranslationRepository]. Kept identical to QuranEnc's own Abduh key
  /// so nothing downstream needs to special-case the string.
  static const String editionKey = 'somali_abduh';

  static const String _table = 'somali_translation';

  /// The picker entry for the bundled Somali translation.
  static const TranslationEdition edition = TranslationEdition(
    key: editionKey,
    name: 'Somali - Mahmud Muhammad Abduh',
    language: 'Somali',
    languageIso: 'so',
    direction: 'ltr',
  );

  final Database _db;

  const BundledSomaliTranslation(this._db);

  /// Every verse of [surah] in the bundled Somali translation, read from
  /// `quran.db` — the same database [QuranDatabaseDataSource] reads Quran
  /// structural metadata from, opened read-only once at startup.
  Future<List<TranslatedAyah>> getSurah(int surah) async {
    final rows = await _db.query(
      _table,
      columns: ['ayah_number', 'text'],
      where: 'surah_id = ?',
      whereArgs: [surah],
      orderBy: 'ayah_number ASC',
    );
    if (rows.isEmpty) {
      throw FormatException('no Somali translation bundled for surah $surah');
    }
    return [
      for (final row in rows)
        TranslatedAyah(
          surah: surah,
          ayah: row['ayah_number'] as int,
          translation: row['text'] as String,
        ),
    ];
  }
}
