import '../../../core/constants/mushaf.dart';
import '../../../core/database/app_database.dart';

/// The `word_notes` table: a reader's short per-word reminders, and its schema
/// history.
///
/// See `BookmarkTable` for why the feature owns its own DDL. This ships at
/// version 4 — the app's schema was already at version 3 for `audio_downloads`
/// before notes existed, so a fresh install runs every step and an upgrading
/// one runs only this.
class WordNoteTable {
  const WordNoteTable._();

  static const String name = 'word_notes';

  static const String columnId = 'id';
  static const String columnSurahNumber = 'surah_number';
  static const String columnAyahNumber = 'ayah_number';
  static const String columnWordIndex = 'word_index';
  static const String columnPageNumber = 'page_number';
  static const String columnText = 'text';
  static const String columnCreatedAt = 'created_at';
  static const String columnUpdatedAt = 'updated_at';

  static const List<SchemaMigration> migrations = [
    SchemaMigration(
      version: 4,
      statements: [
        '''
        CREATE TABLE $name (
          $columnId INTEGER PRIMARY KEY AUTOINCREMENT,
          $columnSurahNumber INTEGER NOT NULL
            CHECK ($columnSurahNumber BETWEEN 1 AND 114),
          $columnAyahNumber INTEGER NOT NULL CHECK ($columnAyahNumber >= 1),
          $columnWordIndex INTEGER NOT NULL CHECK ($columnWordIndex >= 0),
          $columnPageNumber INTEGER NOT NULL
            CHECK ($columnPageNumber BETWEEN ${Mushaf.firstPage} AND ${Mushaf.lastPage}),
          $columnText TEXT NOT NULL,
          $columnCreatedAt INTEGER NOT NULL,
          $columnUpdatedAt INTEGER NOT NULL
        )
        ''',
        // One note per word: this is the database-level guarantee behind
        // "re-holding a word edits its note rather than stacking a second".
        '''
        CREATE UNIQUE INDEX idx_${name}_word
          ON $name ($columnSurahNumber, $columnAyahNumber, $columnWordIndex)
        ''',
        // Covers the one query the reader runs on every page it opens.
        '''
        CREATE INDEX idx_${name}_page
          ON $name ($columnPageNumber)
        ''',
      ],
    ),
  ];
}
