import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// One entry as the pre-SQLite build wrote it: a page, a time and a label.
///
/// It has no Surah, Ayah or Juz' — that context is resolved during the import.
@immutable
class LegacyBookmarkRecord {
  final int pageNumber;
  final DateTime createdAt;
  final String? label;

  const LegacyBookmarkRecord({
    required this.pageNumber,
    required this.createdAt,
    this.label,
  });
}

/// Reads (and retires) the bookmark list the app kept in [SharedPreferences]
/// before bookmarks moved into SQLite.
///
/// Kept, rather than deleted with the old repository, because a reader
/// upgrading from that build has real bookmarks stored in this format and
/// dropping the reader would silently lose them. Once the rows are in the
/// database the key is cleared, so the import runs exactly once per install.
class LegacyBookmarkStore {
  /// The key the old [SharedPreferences] repository wrote under.
  static const String bookmarksKey = 'bookmarks';

  final SharedPreferences _prefs;

  const LegacyBookmarkStore(this._prefs);

  /// True while entries are still waiting to be imported.
  bool get hasPendingBookmarks => _prefs.containsKey(bookmarksKey);

  /// Decodes stored entries, skipping any that no longer parse.
  ///
  /// One corrupt entry must not stop the rest from being carried over, so it is
  /// dropped and the others are kept.
  List<LegacyBookmarkRecord> read() {
    final raw = _prefs.getStringList(bookmarksKey) ?? const <String>[];
    final records = <LegacyBookmarkRecord>[];
    for (final entry in raw) {
      final record = _tryDecode(entry);
      if (record != null) records.add(record);
    }
    return records;
  }

  /// Drops the old key. Called only after the rows are committed, so a crash
  /// mid-import leaves the entries to be picked up on the next launch.
  Future<void> clear() => _prefs.remove(bookmarksKey);

  static LegacyBookmarkRecord? _tryDecode(String raw) {
    try {
      final json = jsonDecode(raw) as Map<String, dynamic>;
      return LegacyBookmarkRecord(
        pageNumber: json['pageNumber'] as int,
        createdAt: DateTime.parse(json['createdAt'] as String),
        label: json['label'] as String?,
      );
    } catch (error) {
      debugPrint('LegacyBookmarkStore: discarding unreadable entry ($error)');
      return null;
    }
  }
}
