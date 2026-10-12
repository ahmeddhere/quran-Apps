import 'package:sqflite/sqflite.dart';

import 'bundled_database.dart';

/// The Hadith tables (`hadith*`, `sunnah_*`) of the bundled database — the
/// Nine Books, built offline by `tool/scrape_sunnah.py` +
/// `tool/build_hadith_db.py` from sunnah.com.
///
/// Bundled reference content, never mixed with user data (which lives in
/// `AppDatabase`/`quran_user.db` — see that class's doc comment).
class HadithDatabase {
  const HadithDatabase._();

  static Future<Database> instance() => BundledDatabase.instance();
}
