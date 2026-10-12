import '../../../core/database/app_database.dart';

/// The `translation_suras` table: one row per (edition, surah) holding the
/// QuranEnc payload for that surah as JSON, so a surah read once shows offline
/// afterward.
///
/// See `BookmarkTable` for why a feature owns its own DDL. This started at
/// schema version 5 — `word_notes` took the app to 4. Version 6 drops the old
/// QuranEnc Somali edition (`somali_yacob`) now that Somali is served from the
/// bundled Abduh table in `quran.db` (see `BundledSomaliTranslation`), so the dead payloads
/// don't linger.
class TranslationCacheTable {
  const TranslationCacheTable._();

  static const String name = 'translation_suras';

  static const String columnEdition = 'edition';
  static const String columnSura = 'sura';
  static const String columnPayload = 'payload';
  static const String columnFetchedAt = 'fetched_at';

  static const List<SchemaMigration> migrations = [
    SchemaMigration(
      version: 5,
      statements: [
        '''
        CREATE TABLE $name (
          $columnEdition TEXT NOT NULL,
          $columnSura INTEGER NOT NULL CHECK ($columnSura BETWEEN 1 AND 114),
          $columnPayload TEXT NOT NULL,
          $columnFetchedAt INTEGER NOT NULL,
          PRIMARY KEY ($columnEdition, $columnSura)
        )
        ''',
      ],
    ),
    SchemaMigration(
      version: 6,
      statements: ["DELETE FROM $name WHERE $columnEdition = 'somali_yacob'"],
    ),
  ];
}
