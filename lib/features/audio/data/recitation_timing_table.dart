import '../../../core/database/app_database.dart';

/// The `recitation_timings` table: where each ayah sits inside a gapless
/// reciter's per-surah audio file (`GaplessReciters`).
///
/// Filled only by `RecitationTimingSync` — nothing is seeded, since a gapless
/// reciter stays hidden until its timings arrive. No reciters table to
/// reference: the reciters themselves are the code catalog, keyed by the same
/// [columnReciterId]. The file an ayah sits in is implied by its surah
/// (`SSS.mp3`), so it is not stored either.
class RecitationTimingTable {
  const RecitationTimingTable._();

  static const String name = 'recitation_timings';

  static const String columnReciterId = 'reciter_id';
  static const String columnSurahNumber = 'surah_number';
  static const String columnAyahNumber = 'ayah_number';
  static const String columnStartMs = 'start_ms';
  static const String columnEndMs = 'end_ms';

  static const List<SchemaMigration> migrations = [
    SchemaMigration(
      version: 19,
      statements: [
        // The primary key is the lookup playback makes, so it needs no
        // separate index.
        '''
        CREATE TABLE $name (
          $columnReciterId INTEGER NOT NULL,
          $columnSurahNumber INTEGER NOT NULL,
          $columnAyahNumber INTEGER NOT NULL,
          $columnStartMs INTEGER NOT NULL,
          $columnEndMs INTEGER NOT NULL,
          PRIMARY KEY ($columnReciterId, $columnSurahNumber, $columnAyahNumber)
        )
        ''',
      ],
    ),
  ];
}
