import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart';

/// The one prebuilt SQLite file that ships in assets — the Quran text and
/// structure, the Nine Books of hadith and the fiqh books, merged by
/// `tool/merge_databases.py`. [QuranDatabase], [HadithDatabase] and
/// [FiqhBooksDatabase] all resolve to this same read-only connection; their
/// tables never overlap, so each keeps reading only its own.
///
/// SQLite cannot read directly from the asset bundle, so the file is copied
/// into the documents directory and opened from there. Copy-on-size-diff is how
/// a shipped update rolls out to existing installs. This is bundled reference
/// content, not user data (which lives in `AppDatabase`/`quran_user.db`).
class BundledDatabase {
  const BundledDatabase._();

  static const String assetPath = 'assets/quran_app.db';
  static const String fileName = 'quran_app.db';

  /// The three files this one replaced; removed from existing installs.
  static const List<String> _legacyFiles = [
    'quran.db',
    'hadith.db',
    'fiqh_books.db',
  ];

  static Future<Database>? _db;

  static Future<Database> instance() => _db ??= _open();

  static Future<Database> _open() async {
    final documentsDir = await getApplicationDocumentsDirectory();
    final dbPath = p.join(documentsDir.path, fileName);
    final file = File(dbPath);

    final assetBytes = await rootBundle.load(assetPath);
    final assetLength = assetBytes.lengthInBytes;

    var needsCopy = true;
    if (file.existsSync()) {
      needsCopy = await file.length() != assetLength;
    }

    if (needsCopy) {
      await file.parent.create(recursive: true);
      await file.writeAsBytes(
        assetBytes.buffer.asUint8List(assetBytes.offsetInBytes, assetLength),
        flush: true,
      );
      debugPrint(
        'BundledDatabase: copied ${assetLength ~/ 1024} KB to $dbPath',
      );
    }

    for (final legacy in _legacyFiles) {
      final old = File(p.join(documentsDir.path, legacy));
      if (old.existsSync()) await old.delete();
    }

    return openDatabase(dbPath, readOnly: true);
  }
}
