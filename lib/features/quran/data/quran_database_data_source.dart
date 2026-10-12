import 'package:sqflite/sqflite.dart';

import '../domain/ayah.dart';
import '../domain/hizb.dart';
import '../domain/jalad.dart';
import '../domain/juz.dart';
import '../domain/maqra.dart';
import '../domain/quran_page.dart';
import '../domain/surah.dart';

/// Reads Quran structural metadata from the bundled SQLite database.
///
/// Every query that returns a sequence is explicitly ordered by its numeric
/// key, so page/Surah/Juz' ordering never depends on physical row order.
class QuranDatabaseDataSource {
  final Database _db;

  const QuranDatabaseDataSource(this._db);

  Future<List<QuranPage>> getPages() async {
    final rows = await _db.query('pages', orderBy: 'page_number ASC');
    return rows.map(_pageFromRow).toList(growable: false);
  }

  Future<List<Surah>> getSurahs() async {
    final rows = await _db.query('surahs', orderBy: 'id ASC');
    return rows.map(_surahFromRow).toList(growable: false);
  }

  Future<List<Juz>> getJuzList() async {
    final rows = await _db.query('juz', orderBy: 'id ASC');
    return rows.map(_juzFromRow).toList(growable: false);
  }

  /// The 240 Maqra' in Mushaf order, each already carrying the Juz' and Jalad
  /// it belongs to — the hierarchy is resolved when the database is built, so
  /// nothing here has to infer it from page numbers.
  Future<List<Maqra>> getMaqraList() async {
    final rows = await _db.query('maqra', orderBy: 'id ASC');
    return rows.map(_maqraFromRow).toList(growable: false);
  }

  /// The 60 Hizb (Xisbi) in Mushaf order.
  Future<List<Hizb>> getHizbList() async {
    final rows = await _db.query('hizb', orderBy: 'id ASC');
    return rows.map(_hizbFromRow).toList(growable: false);
  }

  /// The seven Jalad in Mushaf order.
  Future<List<Jalad>> getJaladList() async {
    final rows = await _db.query('jalad', orderBy: 'id ASC');
    return rows.map(_jaladFromRow).toList(growable: false);
  }

  /// Every verse in Mushaf order. Used to build the in-memory search index.
  Future<List<Ayah>> getAllAyahs() async {
    final rows = await _db.query(
      'quran_text',
      columns: ['surah_id', 'ayah_number', 'text'],
      orderBy: 'surah_id ASC, ayah_number ASC',
    );
    return rows.map(_ayahFromRow).toList(growable: false);
  }

  static QuranPage _pageFromRow(Map<String, Object?> row) => QuranPage(
    pageNumber: row['page_number'] as int,
    startSurahId: row['start_surah_id'] as int,
    startAyahNumber: row['start_ayah_number'] as int,
    juzNumber: row['juz_number'] as int,
  );

  // The source columns are misleadingly named: `name_translation` holds the
  // Latin transliteration ("Al-Faatiha") while `name_en` holds the English
  // meaning ("The Opening"). They are mapped to their true roles here.
  static Surah _surahFromRow(Map<String, Object?> row) => Surah(
    number: row['id'] as int,
    arabicName: row['name_ar'] as String,
    transliteration: (row['name_translation'] as String?) ?? '',
    meaning: (row['name_en'] as String?) ?? '',
    ayahCount: row['ayahs_count'] as int,
    revelationType: (row['surah_type'] as String?)?.toLowerCase() == 'madani'
        ? RevelationType.medinan
        : RevelationType.meccan,
    startPage: row['start_page'] as int,
  );

  static Juz _juzFromRow(Map<String, Object?> row) => Juz(
    number: row['id'] as int,
    startPage: row['start_page'] as int,
    endPage: row['end_page'] as int,
    startSurahId: row['start_surah_id'] as int,
    startAyahNumber: row['start_ayah_number'] as int,
  );

  static Maqra _maqraFromRow(Map<String, Object?> row) => Maqra(
    number: row['id'] as int,
    juzNumber: row['juz_id'] as int,
    jaladNumber: row['jalad_id'] as int,
    startPage: row['start_page'] as int,
    endPage: row['end_page'] as int,
    startSurahId: row['start_surah_id'] as int,
    startAyahNumber: row['start_ayah_number'] as int,
  );

  static Hizb _hizbFromRow(Map<String, Object?> row) => Hizb(
    number: row['id'] as int,
    juzNumber: row['juz_id'] as int,
    startPage: row['start_page'] as int,
    endPage: row['end_page'] as int,
    startSurahId: row['start_surah_id'] as int,
    startAyahNumber: row['start_ayah_number'] as int,
  );

  static Jalad _jaladFromRow(Map<String, Object?> row) => Jalad(
    number: row['id'] as int,
    name: row['name'] as String,
    startPage: row['start_page'] as int,
    endPage: row['end_page'] as int,
    startSurahId: row['start_surah_id'] as int,
    startAyahNumber: row['start_ayah_number'] as int,
  );

  static Ayah _ayahFromRow(Map<String, Object?> row) => Ayah(
    surahId: row['surah_id'] as int,
    ayahNumber: row['ayah_number'] as int,
    text: row['text'] as String,
  );
}
