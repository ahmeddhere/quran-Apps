import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

/// The hadith search table, built on the phone instead of shipped.
///
/// `hadith_search` holds each hadith's text normalized the way
/// `ArabicText.normalize` normalizes a query — vowel marks stripped, letter
/// variants folded, spaces collapsed, lower-cased. It is derived entirely
/// from the `hadith` table, so the APK leaves it out (−14 MB) and the app
/// builds it once into its own file, `hadith_search.db`, next to the
/// content database. One SQL statement does it, in SQLite itself, in well
/// under a minute; it is redone only when the content file changes (an app
/// update), which [_stamp] detects.
///
/// Before the content database dropped the table, it came with it: when the
/// content connection still has `hadith_search`, that copy is used as is.
class HadithSearchIndex {
  final Database _content;

  /// Where `hadith_search.db` lives; null keeps the index in memory (tests,
  /// and a content file with no folder to write beside).
  final String? _directory;

  HadithSearchIndex(this._content, {String? directory})
    : _directory = directory;

  static const String fileName = 'hadith_search.db';

  /// Bump when [_buildSql] changes, so existing installs rebuild.
  static const int _schema = 1;

  Future<Database>? _db;

  /// The connection that holds `hadith_search` — building it first when
  /// needed. Safe to call early to warm it; every caller shares one build.
  Future<Database> database() => _db ??= _open().catchError((Object e) {
    _db = null; // a failed build is retried on the next search
    throw e;
  });

  Future<Database> _open() async {
    final shipped = await _content.rawQuery(
      "SELECT 1 FROM sqlite_master WHERE type = 'table' "
      "AND name = 'hadith_search'",
    );
    if (shipped.isNotEmpty) return _content;

    final stamp = '$_schema:${_contentStamp()}';
    final dir = _directory;
    if (dir == null) return _build(inMemoryDatabasePath, stamp);

    final path = p.join(dir, fileName);
    if (File(path).existsSync()) {
      try {
        final db = await openDatabase(path, readOnly: true);
        final rows = await db.rawQuery(
          "SELECT value FROM meta WHERE key = 'stamp'",
        );
        if (rows.isNotEmpty && rows.first['value'] == stamp) return db;
        await db.close();
      } on Object catch (error) {
        debugPrint('HadithSearchIndex: unreadable index ($error)');
      }
      await deleteDatabase(path);
    }
    try {
      final db = await _build(path, stamp);
      await db.close();
      return openDatabase(path, readOnly: true);
    } on Object {
      await deleteDatabase(path); // never leave a half-built index behind
      rethrow;
    }
  }

  /// The content file's size and last change — both move when an update
  /// ships a new database.
  String _contentStamp() {
    final file = File(_content.path);
    if (!file.existsSync()) return 'memory';
    final stat = file.statSync();
    return '${stat.size}@${stat.modified.millisecondsSinceEpoch}';
  }

  Future<Database> _build(String path, String stamp) async {
    final watch = Stopwatch()..start();
    final db = await openDatabase(path);
    await db.execute('ATTACH DATABASE ? AS content', [_content.path]);
    // No explicit transaction: BEGIN IMMEDIATE would also lock the attached
    // content file. The one INSERT is atomic on its own, and the stamp goes
    // in last, so an index cut short has no stamp and is rebuilt next time.
    await db.execute(
      'CREATE TABLE hadith_search ('
      'hadith_id INTEGER PRIMARY KEY, text TEXT NOT NULL, '
      'chain TEXT NOT NULL)',
    );
    await db.execute(_buildSql);
    await db.execute('DETACH DATABASE content');
    await db.execute(
      'CREATE TABLE meta (key TEXT PRIMARY KEY, value TEXT NOT NULL)',
    );
    await db.insert('meta', {'key': 'stamp', 'value': stamp});
    debugPrint('HadithSearchIndex: built in ${watch.elapsedMilliseconds} ms');
    return db;
  }

  /// One row per hadith, exactly as `tool/build_hadith_db_books9.py` wrote
  /// them: the text with its translation, and the narrator with the chain
  /// (or the text, for a hadith with no separate chain).
  static final String _buildSql =
      'INSERT INTO hadith_search SELECT id, '
      '${_normalized("arabic_text || ' ' || coalesce(translation_text, '')")}, '
      '${_normalized("coalesce(narrator, '') || ' ' || "
      "coalesce(nullif(sanad_text, ''), arabic_text)")} '
      'FROM content.hadith';

  /// [ArabicText.normalize] in SQL, for the characters the data holds: the
  /// harakat (U+064B–U+0655), dagger alef and tatweel go; the four alef
  /// forms, ى ة ؤ ئ fold; line breaks and no-break spaces become spaces and
  /// runs of spaces collapse; and the few capital transliteration letters
  /// SQLite's ASCII-only `lower()` would miss are lowered by hand.
  /// test/hadith_search_index_test.dart checks it against the Dart version.
  static String _normalized(String expression) {
    var e = expression;
    for (var c = 0x064B; c <= 0x0655; c++) {
      e = "replace($e, '${String.fromCharCode(c)}', '')";
    }
    e = "replace($e, '${String.fromCharCode(0x0670)}', '')";
    e = "replace($e, '${String.fromCharCode(0x0640)}', '')";
    for (final alef in const ['آ', 'أ', 'إ', 'ٱ']) {
      e = "replace($e, '$alef', 'ا')";
    }
    const folds = {
      'ى': 'ي', 'ة': 'ه', 'ؤ': 'و', 'ئ': 'ي', //
      'Ḥ': 'ḥ', 'Ā': 'ā', 'Ẓ': 'ẓ', 'Ī': 'ī', 'Ṣ': 'ṣ', 'Ḍ': 'ḍ', 'Í': 'í',
      'Α': 'α',
    };
    folds.forEach((from, to) => e = "replace($e, '$from', '$to')");
    for (final space in const [10, 13, 9, 160]) {
      e = "replace($e, char($space), ' ')";
    }
    for (var i = 0; i < 3; i++) {
      e = "replace($e, '  ', ' ')";
    }
    return 'lower(trim($e))';
  }
}
