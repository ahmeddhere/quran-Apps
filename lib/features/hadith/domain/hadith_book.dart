import 'package:flutter/foundation.dart';

/// One of the Nine Books (Kutub al-Tis'ah) — a whole collection, e.g. Sahih
/// al-Bukhari. Read from `assets/hadith.db`'s `hadith_books` table; see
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
