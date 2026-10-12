import 'package:sqflite/sqflite.dart';

import 'bundled_database.dart';

/// The Quran tables (`surahs`, `pages`, `juz`, `hizb`, `maqra`, `jalad`,
/// `quran_text`, `somali_translation`) of the bundled database.
class QuranDatabase {
  const QuranDatabase._();

  static Future<Database> instance() => BundledDatabase.instance();
}
