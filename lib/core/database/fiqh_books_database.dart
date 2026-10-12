import 'package:sqflite/sqflite.dart';

import 'bundled_database.dart';

/// The fiqh tables of the bundled database: `section` — eleven books split
/// into one deflated section per "كتاب"/"باب", built offline by
/// `tool/build_fiqh_db.py` — and `fiqh_text`, Safinat al-Najaa's hand-set text
/// as one row (see `tool/add_safinah_to_db.py`).
class FiqhBooksDatabase {
  const FiqhBooksDatabase._();

  static Future<Database> instance() => BundledDatabase.instance();
}
