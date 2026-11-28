import '../../../core/database/fiqh_books_database.dart';
import '../domain/fiqh_book.dart';
import '../domain/fiqh_text.dart';
import 'fiqh_db_book.dart';

/// The Fiqh books whose text ships inside the app, keyed by the Arabic title
/// the level screens list them under (see `FiqhLevel.books`). A book missing
/// here is still "coming soon".
class FiqhBookTexts {
  const FiqhBookTexts._();

  /// Safinat al-Najaa: a hand-set text, parsed whole. It lives in the
  /// bundled database's `fiqh_text` table (see `tool/add_safinah_to_db.py`).
  static const _safinah = 'سفينة النجاة';
  static const _safinahKey = 'safinat_al_naja';

  /// The other books: their key in the database's `section` table.
  static const _dbKeys = {
    'مقدمة الحضرمية': '02_muqaddima_hadramiyya',
    'متن أبي شجاع': '03_matn_abi_shuja',
    'فتح القريب المجيب': '01_fath_al_qarib_al_mujib',
    'الياقوت النفيس': '02_al_yaqut_al_nafis',
    'عمدة السالك وعدة الناسك': '03_umdat_al_salik',
    'كفاية الأخيار في حل غاية الاختصار': '04_kifayat_al_akhyar',
    'منهاج الطالبين — (حفظاً أو قراءة بضبط)': '01_minhaj_al_talibin',
    // Added by tool/add_kanz_to_db.py, not build_fiqh_db.py.
    'كنز الراغبين': '02_kanz_al_raghibin',
    'مغني المحتاج': '03_mughni_al_muhtaj',
    'تحفة المحتاج — (ابن حجر الهيتمي)': '01_tuhfat_al_muhtaj',
    'روضة الطالبين وعمدة المفتين — (للإمام النووي)': '02_rawdat_al_talibin',
    'المجموع شرح المهذب — (للإمام النووي)': '03_al_majmu_sharh_al_muhadhdhab',
  };

  static bool hasText(String title) =>
      title == _safinah || _dbKeys.containsKey(title);

  static final _cache = <String, FiqhBook>{};

  /// Opens [title]'s book; kept, so re-opening it doesn't read it again.
  static Future<FiqhBook> load(String title) async {
    final cached = _cache[title];
    if (cached != null) return cached;

    final FiqhBook book;
    if (title == _safinah) {
      final rows = await (await FiqhBooksDatabase.instance()).query(
        'fiqh_text',
        columns: ['body'],
        where: 'book = ?',
        whereArgs: [_safinahKey],
      );
      if (rows.isEmpty) throw StateError('No bundled text for "$title"');
      book = FiqhTextBook(FiqhText.parse(rows.single['body']! as String));
    } else {
      final key = _dbKeys[title];
      if (key == null) throw StateError('No bundled text for "$title"');
      book = await FiqhDbBook.open(await FiqhBooksDatabase.instance(), key);
    }
    return _cache[title] = book;
  }
}
