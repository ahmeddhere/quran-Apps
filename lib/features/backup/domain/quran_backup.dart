import 'dart:convert';

import 'package:flutter/foundation.dart';

/// A tag in a Quran for Android backup.
@immutable
class BackupTag {
  final int id;
  final String name;

  const BackupTag({required this.id, required this.name});

  Map<String, Object?> toJson() => {'id': id, 'name': name};
}

/// A bookmark in a Quran for Android backup.
///
/// [sura] and [ayah] are both null for a page bookmark, and both set for an
/// ayah bookmark. [timestamp] is epoch *seconds*, as Quran for Android writes.
@immutable
class BackupBookmark {
  final int id;
  final int? sura;
  final int? ayah;
  final int page;
  final int timestamp;
  final List<int> tags;

  const BackupBookmark({
    required this.id,
    required this.page,
    required this.timestamp,
    this.sura,
    this.ayah,
    this.tags = const [],
  });

  bool get isPageBookmark => sura == null || ayah == null;

  /// Page bookmarks leave `sura`/`ayah` out entirely, not as nulls.
  Map<String, Object?> toJson() => {
    'id': id,
    if (!isPageBookmark) 'sura': sura,
    if (!isPageBookmark) 'ayah': ayah,
    'page': page,
    'timestamp': timestamp,
    'tags': tags,
  };
}

/// A recent page in a Quran for Android backup. [timestamp] is epoch seconds.
@immutable
class BackupRecentPage {
  final int page;
  final int timestamp;

  const BackupRecentPage({required this.page, required this.timestamp});

  Map<String, Object?> toJson() => {'page': page, 'timestamp': timestamp};
}

/// One stored preference, with its type so it restores as the same kind.
@immutable
class BackupPreference {
  /// `string`, `int`, `double`, `bool` or `stringList`.
  final String type;
  final Object value;

  const BackupPreference(this.type, this.value);

  Map<String, Object?> toJson() => {'type': type, 'value': value};

  static BackupPreference fromJson(Object? raw, String key) {
    final map = QuranBackup._map(raw, 'preference $key');
    final type = map['type'];
    final value = map['value'];
    final ok = switch (type) {
      'string' => value is String,
      'int' => value is int,
      'double' => value is num,
      'bool' => value is bool,
      'stringList' => value is List && value.every((item) => item is String),
      _ => false,
    };
    if (!ok || value == null) {
      throw FormatException('preference $key has a bad value');
    }
    return BackupPreference(
      type as String,
      type == 'stringList'
          ? List<String>.from(value as List)
          : type == 'double'
          ? (value as num).toDouble()
          : value,
    );
  }
}

/// The whole `quran_android.backup` file.
///
/// [tags], [bookmarks] and [recentPages] are Quran for Android's own format.
/// The rest is this app's: [tables] holds whole rows of the other user tables
/// (notes, ayah and hadith tags, hadith bookmarks, reading sessions), keyed by
/// [tableKeys], and [preferences] the user data kept outside the database
/// (Tasbih, calendar notes, Adkar, activity). Quran for Android ignores keys
/// it does not know, so the file still imports there.
///
/// A key missing from a file means "this file says nothing about it": import
/// leaves that data alone rather than wiping it.
@immutable
class QuranBackup {
  /// JSON keys of the extra tables a backup may carry.
  static const List<String> tableKeys = [
    'ayahTags',
    'hadithTags',
    'wordNotes',
    'hadithNotes',
    'hadithBookmarks',
    'readingSessions',
  ];

  final List<BackupTag> tags;
  final List<BackupBookmark> bookmarks;
  final List<BackupRecentPage> recentPages;

  /// Rows per [tableKeys] entry; only the keys the file has.
  final Map<String, List<Map<String, Object?>>> tables;

  /// Null when the file has no `preferences` block.
  final Map<String, BackupPreference>? preferences;

  const QuranBackup({
    this.tags = const [],
    this.bookmarks = const [],
    this.recentPages = const [],
    this.tables = const {},
    this.preferences,
  });

  /// Whether this file restores more than Quran for Android's three lists.
  bool get hasAppData => tables.isNotEmpty || preferences != null;

  Map<String, Object?> toJson() => {
    'tags': [for (final tag in tags) tag.toJson()],
    'bookmarks': [for (final bookmark in bookmarks) bookmark.toJson()],
    'recentPages': [for (final page in recentPages) page.toJson()],
    for (final key in tableKeys)
      if (tables[key] != null) key: tables[key],
    if (preferences != null)
      'preferences': {
        for (final entry in preferences!.entries)
          entry.key: entry.value.toJson(),
      },
  };

  String encode() => jsonEncode(toJson());

  /// Parses a backup file's text.
  ///
  /// Throws [FormatException] for anything that is not the backup's shape —
  /// the caller shows one "invalid backup" message for all of them. A missing
  /// list reads as empty, but a file with none of the three is rejected: that
  /// is some other JSON file, not a backup.
  static QuranBackup decode(String source) {
    final root = jsonDecode(source);
    if (root is! Map<String, Object?>) {
      throw const FormatException('backup is not a JSON object');
    }
    if (!root.containsKey('bookmarks') &&
        !root.containsKey('tags') &&
        !root.containsKey('recentPages')) {
      throw const FormatException('backup has none of the expected lists');
    }

    final tags = _list(root['tags'], 'tags')
        .map((raw) {
          final map = _map(raw, 'tag');
          final name = map['name'];
          if (name is! String) {
            throw const FormatException('tag without a name');
          }
          return BackupTag(id: _int(map['id'], 'tag id'), name: name);
        })
        .toList(growable: false);

    final bookmarks = _list(root['bookmarks'], 'bookmarks')
        .map((raw) {
          final map = _map(raw, 'bookmark');
          return BackupBookmark(
            id: _int(map['id'], 'bookmark id'),
            sura: _optionalInt(map['sura'], 'sura'),
            ayah: _optionalInt(map['ayah'], 'ayah'),
            page: _int(map['page'], 'page'),
            timestamp: _int(map['timestamp'], 'timestamp'),
            tags: _list(
              map['tags'],
              'bookmark tags',
            ).map((id) => _int(id, 'bookmark tag id')).toList(growable: false),
          );
        })
        .toList(growable: false);

    final recentPages = _list(root['recentPages'], 'recentPages')
        .map((raw) {
          final map = _map(raw, 'recent page');
          return BackupRecentPage(
            page: _int(map['page'], 'recent page'),
            timestamp: _int(map['timestamp'], 'recent timestamp'),
          );
        })
        .toList(growable: false);

    final tables = <String, List<Map<String, Object?>>>{
      for (final key in tableKeys)
        if (root.containsKey(key))
          key: _list(root[key], key)
              .map((raw) {
                final row = _map(raw, '$key row');
                for (final value in row.values) {
                  if (value != null &&
                      value is! num &&
                      value is! String &&
                      value is! bool) {
                    throw FormatException('$key row has a nested value');
                  }
                }
                return row;
              })
              .toList(growable: false),
    };

    final rawPreferences = root['preferences'];
    final preferences = rawPreferences == null
        ? null
        : {
            for (final entry in _map(rawPreferences, 'preferences').entries)
              entry.key: BackupPreference.fromJson(entry.value, entry.key),
          };

    return QuranBackup(
      tags: tags,
      bookmarks: bookmarks,
      recentPages: recentPages,
      tables: tables,
      preferences: preferences,
    );
  }

  /// The CSV export: one `bookmark` row per bookmark (with tag *names*,
  /// `;`-separated) and one `recent` row per recent page (empty sura/ayah).
  /// Export only — there is no CSV import.
  String toCsv() {
    final tagNames = {for (final tag in tags) tag.id: tag.name};
    final rows = <List<Object?>>[
      ['type', 'sura', 'ayah', 'page', 'timestamp', 'tags'],
      for (final bookmark in bookmarks)
        [
          'bookmark',
          bookmark.isPageBookmark ? null : bookmark.sura,
          bookmark.isPageBookmark ? null : bookmark.ayah,
          bookmark.page,
          bookmark.timestamp,
          bookmark.tags.map((id) => tagNames[id]).whereType<String>().join(';'),
        ],
      for (final page in recentPages)
        ['recent', null, null, page.page, page.timestamp, null],
    ];
    return '${rows.map((row) => row.map(_csvField).join(',')).join('\r\n')}\r\n';
  }

  static String _csvField(Object? value) {
    final text = value?.toString() ?? '';
    if (text.contains(RegExp(r'[",\r\n]'))) {
      return '"${text.replaceAll('"', '""')}"';
    }
    return text;
  }

  static List<Object?> _list(Object? value, String what) {
    if (value == null) return const [];
    if (value is List<Object?>) return value;
    throw FormatException('$what is not a list');
  }

  static Map<String, Object?> _map(Object? value, String what) {
    if (value is Map<String, Object?>) return value;
    throw FormatException('$what is not an object');
  }

  static int _int(Object? value, String what) {
    if (value is int) return value;
    if (value is double && value == value.truncateToDouble()) {
      return value.toInt();
    }
    throw FormatException('$what is not an integer');
  }

  static int? _optionalInt(Object? value, String what) =>
      value == null ? null : _int(value, what);
}
