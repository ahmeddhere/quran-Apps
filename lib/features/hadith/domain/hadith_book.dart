import 'package:flutter/foundation.dart';

/// One hadith collection, e.g. Sahih al-Bukhari: the Nine Books (Kutub
/// al-Tis'ah), then Ma'alim as-Sunnah (`tool/add_maalim_to_db.py`). Read from `assets/hadith.db`'s `hadith_books` table; see
/// `tool/build_hadith_db.py`.
@immutable
class HadithBook {
  final int id;
  final String slug;
  final String nameAr;
  final String nameEn;
  final int sortOrder;

  const HadithBook({
    required this.id,
    required this.slug,
    required this.nameAr,
    required this.nameEn,
    required this.sortOrder,
  });
}
