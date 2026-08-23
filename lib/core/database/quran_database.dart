import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart';

/// Opens the prebuilt Quran SQLite database that ships in assets.
///
/// SQLite cannot read directly from the asset bundle, so on first launch the
/// database is copied once into the app's documents directory and opened from
/// there read-only. Subsequent launches reuse the copy.
class QuranDatabase {
  const QuranDatabase._();

  /// Prebuilt database bundled with the app.
  static const String assetPath = 'assets/quran.db';

  /// Filename used for the on-device copy.
  static const String fileName = 'quran.db';

  static Database? _db;

  static Future<Database> instance() async {
    return _db ??= await _open();
  }

  static Future<Database> _open() async {
    final documentsDir = await getApplicationDocumentsDirectory();
    final dbPath = p.join(documentsDir.path, fileName);
    final file = File(dbPath);

    // Re-copy when missing or when the bundled asset is a different size,
    // which is how a shipped database update rolls out to existing installs.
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
      debugPrint('QuranDatabase: copied ${assetLength ~/ 1024} KB to $dbPath');
    }

    return openDatabase(dbPath, readOnly: true);
  }
}
