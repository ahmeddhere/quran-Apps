import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite/sqflite.dart';

import '../../../core/constants/mushaf.dart';
import '../../bookmarks/data/bookmark_table.dart';
import '../../bookmarks/data/bookmark_tag_table.dart';
import '../../bookmarks/domain/page_bookmark_factory.dart';
import '../../hadith/data/hadith_bookmark_table.dart';
import '../../hadith/data/hadith_note_table.dart';
import '../../notes/data/word_note_table.dart';
import '../../quran/domain/quran_metadata_repository.dart';
import '../../reading_progress/data/last_page_table.dart';
import '../../sessions/data/reading_session_table.dart';
import '../../tags/data/ayah_tag_table.dart';
import '../../tags/data/hadith_tag_table.dart';
import '../../tags/data/tag_table.dart';
import '../domain/quran_backup.dart';

/// Builds, writes and restores Quran for Android–compatible backups of the
/// user's bookmarks, tags and recent pages — and, on top of that format, the
/// rest of what the user made here: notes, ayah and hadith tags, hadith
/// bookmarks, reading sessions, and the Tasbih / calendar / Adkar / activity
/// data kept in preferences.
///
/// The app's `bookmarks` and `tags` tables keep their own column names; this
/// is the one place that maps them to the backup's fields:
///
/// | backup        | `bookmarks` column            |
/// |---------------|-------------------------------|
/// | id            | id                            |
/// | sura, ayah    | surah_id, ayah_number         |
/// | page          | page_number                   |
/// | timestamp (s) | created_at (ms)               |
class QuranBackupService {
  static const String backupDirectoryName = 'backups';
  static const String jsonFileName = 'quran_android.backup';
  static const String csvFileName = 'quran_android.backup.csv';

  /// [QuranBackup.tableKeys] → the table each one holds.
  static const Map<String, String> tableNames = {
    'ayahTags': AyahTagTable.name,
    'hadithTags': HadithTagTable.name,
    'wordNotes': WordNoteTable.name,
    'hadithNotes': HadithNoteTable.name,
    'hadithBookmarks': HadithBookmarkTable.name,
    'readingSessions': ReadingSessionTable.name,
  };

  /// Tables whose rows point at `tags`: deleting the tags cascades them, so a
  /// file that does not carry them gets them re-attached by tag name.
  static const Map<String, String> _tagLinkTables = {
    'ayahTags': AyahTagTable.name,
    'hadithTags': HadithTagTable.name,
  };

  /// Preferences that hold user data rather than settings: everything under
  /// these prefixes, plus [_preferenceKeys].
  static const List<String> _preferencePrefixes = [
    'tasbih.',
    'hijri_calendar.',
    'adkar.',
  ];
  static const List<String> _preferenceKeys = [
    'activity_log_v1',
    'activity_khatma_v1',
    'hadith_last_read_position',
    'last_read_page',
  ];

  static bool isBackedUpPreference(String key) =>
      _preferenceKeys.contains(key) ||
      _preferencePrefixes.any((prefix) => key.startsWith(prefix));

  final Database _db;
  final QuranMetadataRepository _metadata;
  final SharedPreferences? _prefs;
  final Future<Directory> Function() _baseDirectory;

  QuranBackupService(
    this._db,
    this._metadata, {
    SharedPreferences? prefs,
    Future<Directory> Function()? baseDirectory,
  }) : _prefs = prefs,
       _baseDirectory = baseDirectory ?? _appExternalFilesDir;

  /// `<appExternalFilesDir>` on Android (`getExternalFilesDir(null)`); the
  /// documents directory where there is no such thing.
  static Future<Directory> _appExternalFilesDir() async {
    if (!kIsWeb && Platform.isAndroid) {
      final external = await getExternalStorageDirectory();
      if (external != null) return external;
    }
    return getApplicationDocumentsDirectory();
  }

  // ---- export -------------------------------------------------------------

  /// Everything a backup holds, read from the database.
  Future<QuranBackup> read() async {
    final tagRows = await _db.query(
      TagTable.name,
      columns: [TagTable.columnId, TagTable.columnName],
      orderBy: TagTable.columnId,
    );
    final linkRows = await _db.query(
      BookmarkTagTable.name,
      columns: [
        BookmarkTagTable.columnBookmarkId,
        BookmarkTagTable.columnTagId,
      ],
      orderBy: BookmarkTagTable.columnId,
    );
    final bookmarkRows = await _db.query(
      BookmarkTable.name,
      orderBy: BookmarkTable.columnId,
    );
    final recentRows = await _db.query(
      LastPageTable.name,
      orderBy: LastPageTable.orderByNewest,
    );

    final tagsByBookmark = <int, List<int>>{};
    for (final row in linkRows) {
      tagsByBookmark
          .putIfAbsent(row[BookmarkTagTable.columnBookmarkId] as int, () => [])
          .add(row[BookmarkTagTable.columnTagId] as int);
    }

    final tables = <String, List<Map<String, Object?>>>{};
    for (final entry in tableNames.entries) {
      tables[entry.key] = await _db.query(entry.value, orderBy: 'rowid');
    }

    return QuranBackup(
      tables: tables,
      preferences: _readPreferences(),
      tags: [
        for (final row in tagRows)
          BackupTag(
            id: row[TagTable.columnId] as int,
            name: row[TagTable.columnName] as String,
          ),
      ],
      bookmarks: [
        for (final row in bookmarkRows) _toBackupBookmark(row, tagsByBookmark),
      ],
      recentPages: [
        for (final row in recentRows)
          BackupRecentPage(
            page: row[LastPageTable.columnPage] as int,
            timestamp: _seconds(row[LastPageTable.columnAddedDate] as int),
          ),
      ],
    );
  }

  Map<String, BackupPreference>? _readPreferences() {
    final prefs = _prefs;
    if (prefs == null) return null;
    final keys = prefs.getKeys().where(isBackedUpPreference).toList()..sort();
    final result = <String, BackupPreference>{};
    for (final key in keys) {
      final preference = switch (prefs.get(key)) {
        final String v => BackupPreference('string', v),
        final bool v => BackupPreference('bool', v),
        final int v => BackupPreference('int', v),
        final double v => BackupPreference('double', v),
        final List<Object?> v => BackupPreference(
          'stringList',
          v.whereType<String>().toList(),
        ),
        _ => null,
      };
      if (preference != null) result[key] = preference;
    }
    return result;
  }

  BackupBookmark _toBackupBookmark(
    Map<String, Object?> row,
    Map<int, List<int>> tagsByBookmark,
  ) {
    final id = row[BookmarkTable.columnId] as int;
    final pageNumber = row[BookmarkTable.columnPageNumber] as int;
    final surah = row[BookmarkTable.columnSurahId] as int;
    final ayah = row[BookmarkTable.columnAyahNumber] as int;
    // A page bookmark stores the verse its page opens with as context. Any
    // other verse came in as an ayah bookmark, and goes back out as one.
    final page = _metadata.getPage(pageNumber);
    final isPageBookmark =
        page.startSurahId == surah && page.startAyahNumber == ayah;
    return BackupBookmark(
      id: id,
      sura: isPageBookmark ? null : surah,
      ayah: isPageBookmark ? null : ayah,
      page: pageNumber,
      timestamp: _seconds(row[BookmarkTable.columnCreatedAt] as int),
      tags: tagsByBookmark[id] ?? const [],
    );
  }

  /// Writes `backups/quran_android.backup` and returns the file.
  Future<File> exportJson() async {
    final backup = await read();
    return _write(jsonFileName, backup.encode());
  }

  /// Writes `backups/quran_android.backup.csv` and returns the file.
  Future<File> exportCsv() async {
    final backup = await read();
    return _write(csvFileName, backup.toCsv());
  }

  Future<File> _write(String fileName, String contents) async {
    final base = await _baseDirectory();
    final directory = Directory(p.join(base.path, backupDirectoryName));
    await directory.create(recursive: true);
    final file = File(p.join(directory.path, fileName));
    return file.writeAsString(contents, flush: true);
  }

  // ---- import -------------------------------------------------------------

  /// Replaces every bookmark, tag, bookmark–tag link and recent page with
  /// [backup]'s, keeping the backup's ids — plus each extra table and the
  /// preferences block the file carries. The database part is one
  /// transaction, so a failure leaves the old data exactly as it was.
  ///
  /// Data the file says nothing about is left alone: a plain Quran for
  /// Android backup does not wipe this app's notes. Ayah and hadith tags
  /// cascade away with the tags, so when the file lacks them they are
  /// re-attached to the imported tag of the same name, where it has one.
  ///
  /// Throws [FormatException] when the backup holds a value the tables
  /// cannot (a page outside the Mushaf, a Surah past 114).
  Future<void> restore(QuranBackup backup) async {
    _validate(backup);
    final now = DateTime.now().millisecondsSinceEpoch;

    await _db.transaction((txn) async {
      final columns = <String, Set<String>>{};
      Future<Set<String>> columnsOf(String table) async => columns[table] ??= {
        for (final row in await txn.rawQuery('PRAGMA table_info($table)'))
          row['name'] as String,
      };

      final kept = <String, List<Map<String, Object?>>>{};
      for (final entry in _tagLinkTables.entries) {
        if (backup.tables.containsKey(entry.key)) continue;
        kept[entry.value] = await txn.rawQuery(
          'SELECT t.${TagTable.columnName} AS tag_name, a.* '
          'FROM ${entry.value} a '
          'JOIN ${TagTable.name} t ON t.${TagTable.columnId} = a.tag_id',
        );
      }

      await txn.delete(BookmarkTagTable.name);
      await txn.delete(BookmarkTable.name);
      await txn.delete(TagTable.name);
      await txn.delete(LastPageTable.name);
      for (final key in backup.tables.keys) {
        await txn.delete(tableNames[key]!);
      }

      // Tag names are unique (case-insensitively) here; a backup with two
      // tags of one name keeps the first and points the other's links at it.
      final tagIds = <int, int>{};
      final tagIdsByName = <String, int>{};
      for (final tag in backup.tags) {
        final key = tag.name.toLowerCase();
        final existing = tagIdsByName[key];
        if (existing != null) {
          tagIds[tag.id] = existing;
          continue;
        }
        await txn.insert(TagTable.name, {
          TagTable.columnId: tag.id,
          TagTable.columnName: tag.name,
          TagTable.columnCreatedAt: now,
        });
        tagIds[tag.id] = tag.id;
        tagIdsByName[key] = tag.id;
      }

      // One bookmark per page here; Quran for Android allows a page bookmark
      // and ayah bookmarks on the same page. The first one in the file wins.
      final pagesTaken = <int>{};
      for (final bookmark in backup.bookmarks) {
        if (!pagesTaken.add(bookmark.page)) continue;
        final context = PageBookmarkFactory.create(bookmark.page, _metadata);
        final surah = bookmark.isPageBookmark
            ? context.surahId
            : bookmark.sura!;
        final createdAt = bookmark.timestamp * 1000;
        await txn.insert(BookmarkTable.name, {
          BookmarkTable.columnId: bookmark.id,
          BookmarkTable.columnPageNumber: bookmark.page,
          BookmarkTable.columnSurahId: surah,
          BookmarkTable.columnAyahNumber: bookmark.isPageBookmark
              ? context.ayahNumber
              : bookmark.ayah!,
          BookmarkTable.columnJuzNumber: context.juzNumber,
          BookmarkTable.columnLabel: PageBookmarkFactory.surahFor(
            surah,
            _metadata,
          )?.transliteration,
          BookmarkTable.columnCreatedAt: createdAt,
          BookmarkTable.columnUpdatedAt: createdAt,
        });
        for (final tagId in bookmark.tags) {
          final resolved = tagIds[tagId];
          if (resolved == null) continue; // a link to a tag the file lacks
          await txn.insert(BookmarkTagTable.name, {
            BookmarkTagTable.columnBookmarkId: bookmark.id,
            BookmarkTagTable.columnTagId: resolved,
            BookmarkTagTable.columnAddedDate: createdAt,
          }, conflictAlgorithm: ConflictAlgorithm.ignore);
        }
      }

      for (final recent in backup.recentPages) {
        await txn.insert(LastPageTable.name, {
          LastPageTable.columnPage: recent.page,
          LastPageTable.columnAddedDate: recent.timestamp * 1000,
        }, conflictAlgorithm: ConflictAlgorithm.ignore);
      }

      // The extra tables, row for row and id for id. Columns this build does
      // not have (a backup from a newer one) are dropped; a tag link whose
      // tag the file lacks is skipped rather than failing the import.
      for (final entry in backup.tables.entries) {
        final table = tableNames[entry.key]!;
        final known = await columnsOf(table);
        final isTagLink = _tagLinkTables.containsKey(entry.key);
        for (final row in entry.value) {
          final values = <String, Object?>{
            for (final column in row.entries)
              if (known.contains(column.key))
                column.key: switch (column.value) {
                  final bool v => v ? 1 : 0,
                  final other => other,
                },
          };
          if (isTagLink) {
            final resolved = tagIds[values['tag_id']];
            if (resolved == null) continue;
            values['tag_id'] = resolved;
          }
          await txn.insert(
            table,
            values,
            conflictAlgorithm: isTagLink ? ConflictAlgorithm.ignore : null,
          );
        }
      }

      for (final entry in kept.entries) {
        final known = await columnsOf(entry.key);
        for (final row in entry.value) {
          final tagId = tagIdsByName[(row['tag_name'] as String).toLowerCase()];
          if (tagId == null) continue;
          await txn.insert(entry.key, {
            for (final column in row.entries)
              if (column.key != 'id' &&
                  column.key != 'tag_name' &&
                  known.contains(column.key))
                column.key: column.value,
            'tag_id': tagId,
          }, conflictAlgorithm: ConflictAlgorithm.ignore);
        }
      }
    });

    await _restorePreferences(backup.preferences);
  }

  /// Sets every backed-up preference the file has and clears the ones it
  /// does not — only keys [isBackedUpPreference] accepts, so a file cannot
  /// change the app's settings. Nothing happens without a `preferences`
  /// block.
  Future<void> _restorePreferences(
    Map<String, BackupPreference>? preferences,
  ) async {
    final prefs = _prefs;
    if (prefs == null || preferences == null) return;
    for (final key in prefs.getKeys().where(isBackedUpPreference).toList()) {
      if (!preferences.containsKey(key)) await prefs.remove(key);
    }
    for (final entry in preferences.entries) {
      if (!isBackedUpPreference(entry.key)) continue;
      final value = entry.value.value;
      switch (entry.value.type) {
        case 'string':
          await prefs.setString(entry.key, value as String);
        case 'int':
          await prefs.setInt(entry.key, value as int);
        case 'double':
          await prefs.setDouble(entry.key, value as double);
        case 'bool':
          await prefs.setBool(entry.key, value as bool);
        case 'stringList':
          await prefs.setStringList(entry.key, value as List<String>);
      }
    }
  }

  static void _validate(QuranBackup backup) {
    for (final bookmark in backup.bookmarks) {
      if (!Mushaf.containsPage(bookmark.page)) {
        throw FormatException('bookmark page ${bookmark.page} out of range');
      }
      final sura = bookmark.sura;
      final ayah = bookmark.ayah;
      if (sura != null && (sura < 1 || sura > 114)) {
        throw FormatException('bookmark sura $sura out of range');
      }
      if (ayah != null && ayah < 1) {
        throw FormatException('bookmark ayah $ayah out of range');
      }
    }
    for (final recent in backup.recentPages) {
      if (!Mushaf.containsPage(recent.page)) {
        throw FormatException('recent page ${recent.page} out of range');
      }
    }
  }

  static int _seconds(int milliseconds) => milliseconds ~/ 1000;
}
