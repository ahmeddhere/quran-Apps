import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:package_info_plus/package_info_plus.dart';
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
    final stampFile = File('$dbPath.stamp');

    // Loading the asset to learn its size reads (and inflates) the whole
    // file — hundreds of MB — which cost seconds on every launch. The asset
    // can only change when the app is installed or updated, so that check
    // runs once per install: the install's stamp, saved after it, skips it
    // on every launch after.
    final stamp = await _installStamp();
    final checked =
        stamp != null &&
        file.existsSync() &&
        stampFile.existsSync() &&
        stampFile.readAsStringSync() == stamp;

    if (!checked) {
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
      if (stamp != null) {
        try {
          await stampFile.writeAsString(stamp, flush: true);
        } on FileSystemException catch (error) {
          debugPrint('BundledDatabase: stamp not saved ($error)');
        }
      }
    }

    for (final legacy in _legacyFiles) {
      final old = File(p.join(documentsDir.path, legacy));
      if (old.existsSync()) await old.delete();
    }

    return openDatabase(dbPath, readOnly: true);
  }

  /// This install of the app — changes with every install and update — or
  /// null when the platform cannot say, which keeps the full asset check.
  static Future<String?> _installStamp() async {
    try {
      final info = await PackageInfo.fromPlatform().timeout(
        const Duration(seconds: 2),
      );
      final updated = info.updateTime ?? info.installTime;
      if (updated == null) return null;
      return '${info.version}+${info.buildNumber}'
          '@${updated.millisecondsSinceEpoch}';
    } on Object catch (error) {
      debugPrint('BundledDatabase: no install stamp ($error)');
      return null;
    }
  }
}
