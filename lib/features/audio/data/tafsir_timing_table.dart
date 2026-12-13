import '../../../core/database/app_database.dart';
import 'tafsir_timing_seed_data.dart';

/// The `tafsir_reciters` table: who a set of tafsir timings belongs to.
///
/// See `BookmarkTable` for why the feature owns its own DDL. Both this and
/// [TafsirTimingTable] ship at version 11 — the app's schema was already at
/// version 10 for `hadith_tags` before tafsir timings existed, so a fresh
/// install runs every step and an upgrading one runs only this.
class TafsirReciterTable {
  const TafsirReciterTable._();

  static const String name = 'tafsir_reciters';

  static const String columnId = 'id';
  static const String columnName = 'name';

  /// Sheekh Abdiqani Cayni, the first tafsir reciter shipped. Held as a
  /// constant because [TafsirTimingTable] rows reference it by id: an import
  /// writes `reciterId: TafsirReciterTable.abdiqaniCayniId` rather than a
  /// bare `1` that means nothing at the call site.
  static const int abdiqaniCayniId = 1;
  static const String abdiqaniCayniName = 'Sheekh Abdiqani Cayni';

  /// Recorded in lessons of his own — see `TimedTafsirReciters`.
  static const int aliMohamedSalahId = 8;
  static const String aliMohamedSalahName = 'Sh. Dr. Ali Mohamed Salah';

  /// Names the app owns. The timing server still publishes id 1 under the
  /// old name (Sheekh Ali Mohamed Salah), and a sync used to copy it over this
  /// one — English only, since `reciter_names.dart` has no Arabic for it. A
  /// known id always shows its name from here, whatever the server says.
  static const Map<int, String> knownNames = {
    abdiqaniCayniId: abdiqaniCayniName,
    aliMohamedSalahId: aliMohamedSalahName,
  };

  /// [knownNames] for [id], else [fallback] (the server's or the stored name).
  static String nameFor(int id, String fallback) => knownNames[id] ?? fallback;

  static const List<SchemaMigration> migrations = [
    SchemaMigration(
      version: 11,
      statements: [
        // No AUTOINCREMENT: these ids come from the timing data being
        // imported, not from the device, so a row is inserted under the id it
        // already has rather than being handed a new one.
        '''
        CREATE TABLE $name (
          $columnId INTEGER PRIMARY KEY,
          $columnName TEXT NOT NULL
        )
        ''',
      ],
    ),
    // Seeded rather than imported at runtime, the way `AdkarTable` ships the
    // Hisnul Muslim catalog: the reciter exists the moment the table does, so
    // inserting his timings never has to create him first (the foreign key on
    // `tafsir_timings` would otherwise reject the very first row).
    SchemaMigration(
      version: 12,
      statements: [
        // OR IGNORE so a device that already holds this id from an earlier
        // import keeps its own row instead of failing the whole migration
        // batch — which would roll back every step in the run.
        '''
        INSERT OR IGNORE INTO $name ($columnId, $columnName)
        VALUES ($abdiqaniCayniId, 'Sheekh Abdiqani Cayni')
        ''',
      ],
    ),
    // The sheikh of these recordings was first published under another name
    // (Sheekh Ali Mohamed Salah). A device seeded then keeps that row, and the
    // timing sync only rewrites the name when his timings change, so it is
    // put right here.
    SchemaMigration(
      version: 20,
      statements: [
        '''
        UPDATE $name SET $columnName = '$abdiqaniCayniName'
        WHERE $columnId = $abdiqaniCayniId
        ''',
      ],
    ),
  ];
}

/// The `tafsir_timings` table: where each ayah's tafsir starts and ends inside
/// a reciter's audio file.
///
/// Ships in the same version as [TafsirReciterTable], whose rows it references.
/// `PRAGMA foreign_keys = ON` is set in `AppDatabase`, so an inserted timing
/// must name a reciter that exists — import the reciter first.
class TafsirTimingTable {
  const TafsirTimingTable._();

  static const String name = 'tafsir_timings';

  static const String columnId = 'id';
  static const String columnReciterId = 'reciter_id';
  static const String columnFileName = 'file_name';
  static const String columnSurahNumber = 'surah_number';
  static const String columnAyahNumber = 'ayah_number';
  static const String columnStartMs = 'start_ms';
  static const String columnEndMs = 'end_ms';

  /// Playback order within a file — what a "follow along" read of the timings
  /// needs, and the order a lookup by position scans in.
  static const String orderByPosition =
      '$columnSurahNumber ASC, $columnAyahNumber ASC, $columnStartMs ASC';

  static const List<SchemaMigration> migrations = [
    SchemaMigration(
      version: 11,
      statements: [
        // One row per reciter/file/ayah: re-importing the same timing file is
        // then a no-op at the database level instead of something every
        // caller has to check for first.
        '''
        CREATE TABLE $name (
          $columnId INTEGER PRIMARY KEY,
          $columnReciterId INTEGER NOT NULL,
          $columnFileName TEXT NOT NULL,
          $columnSurahNumber INTEGER NOT NULL,
          $columnAyahNumber INTEGER NOT NULL,
          $columnStartMs INTEGER NOT NULL,
          $columnEndMs INTEGER NOT NULL,
          FOREIGN KEY ($columnReciterId)
            REFERENCES ${TafsirReciterTable.name} (${TafsirReciterTable.columnId}),
          UNIQUE ($columnReciterId, $columnFileName, $columnSurahNumber, $columnAyahNumber)
        )
        ''',
        // No separate index for the reader's lookup: the UNIQUE constraint
        // above already indexes (reciter, file, surah, ayah), which is both
        // the filter and the playback order [orderByPosition] asks for.
      ],
    ),
    // Every timing for Sheekh Abdiqani Cayni, straight into this table —
    // there is no timing file in the app's assets. Generated from the edited
    // JSON by `tool/generate_tafsir_timing_seed.py`, the way `AdkarTable`
    // ships the Hisnul Muslim catalog.
    //
    // Clears the reciter's rows first, so a phone that already held an older
    // set (the app used to import one from an asset at startup) ends up with
    // exactly this one, not both. Runs after v12, which seeds the reciter the
    // rows' foreign key points at.
    //
    // To ship corrected timings: regenerate the seed file and add a new step
    // (v15, …) with these same two statements. A phone past v13 only runs the
    // new step; a fresh install runs both, which lands on the same rows.
    SchemaMigration(
      version: seedVersion,
      statements: [
        'DELETE FROM $name '
            'WHERE $columnReciterId = ${TafsirReciterTable.abdiqaniCayniId}',
        ...tafsirTimingSeedStatements,
      ],
    ),
    // The audio files on the server were renamed with underscores in place of
    // spaces ("Tafsiirka_Xisbiga_1-aad.mp3"): a space travels in a URL as
    // %20, which some mobile proxies rewrite, and the server then answered
    // 404. Renames the stored file names in place — the rows, their timings
    // and ids are otherwise untouched, and nothing is deleted or re-inserted.
    // A no-op on a fresh install, whose v13 seed already has underscores.
    SchemaMigration(
      version: fileNameFixVersion,
      statements: [
        'UPDATE $name '
            "SET $columnFileName = REPLACE($columnFileName, ' ', '_') "
            'WHERE $columnReciterId = ${TafsirReciterTable.abdiqaniCayniId} '
            "AND $columnFileName LIKE '% %'",
      ],
    ),
    // Corrected timings for "Tafsiirka Xisbiga 59-aad.mp3" (surahs 78-86):
    // the ayah boundaries were re-edited from 108 coarse clips to 276 finer
    // ones. Re-running the full seed is a no-op for every other file, since
    // (reciter, file, surah, ayah) already matches and INSERT OR IGNORE skips
    // it; only this file's rows actually change, via the DELETE above them.
    SchemaMigration(
      version: correctedTimingsVersion,
      statements: [
        'DELETE FROM $name '
            'WHERE $columnReciterId = ${TafsirReciterTable.abdiqaniCayniId}',
        ...tafsirTimingSeedStatements,
      ],
    ),
  ];

  /// The schema version whose step puts the timings in — see [migrations].
  static const int seedVersion = 13;

  /// The schema version whose step renames the audio files to their
  /// underscore names — see [migrations].
  static const int fileNameFixVersion = 14;

  /// The schema version whose step re-seeds the corrected
  /// "Tafsiirka Xisbiga 59-aad.mp3" timings — see [migrations].
  static const int correctedTimingsVersion = 15;
}
