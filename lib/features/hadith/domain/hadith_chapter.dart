import 'package:flutter/foundation.dart';

/// One chapter (sunnah.com calls it a "book" within a collection, e.g.
/// "Book 1: Revelation" inside Sahih al-Bukhari) — the second step of the
/// Nine Books → Chapters → Hadith Detail flow.
@immutable
class HadithChapter {
  final int id;
  final int bookId;
  final int chapterNumber;
  final String? titleAr;
  final String? titleEn;

  /// This Kitab's own path on sunnah.com — "1", "35b", "introduction" —
  /// stored as `hadith_chapters.source_id`. Null only for chapters built
  /// in tests without one.
  final String? sourceId;

  /// The Kitab heading's full wording where [titleAr] had to be shortened
  /// for lists (it ends "…" there) — what the reader's Kitab page shows.
  /// Null when [titleAr] is already the whole heading.
  final String? introAr;

  const HadithChapter({
    required this.id,
    required this.bookId,
    required this.chapterNumber,
    required this.titleAr,
    required this.titleEn,
    this.sourceId,
    this.introAr,
  });

  /// The Kitab number exactly as sunnah.com prints it — "35b" for Nasa'i's
  /// split Kitab, not its integer [chapterNumber] (35, shared with Kitab 35).
  /// Null for an introduction (Muqaddimah), which sunnah.com doesn't number.
  String? get numberLabel {
    final source = sourceId;
    if (source == null) return '$chapterNumber';
    return RegExp(r'^\d').hasMatch(source) ? source : null;
  }

  /// What a chapter row/app bar shows — Arabic first, since this is Arabic
  /// religious text read primarily in Arabic; English only where sunnah.com
  /// has no Arabic title for a chapter (rare) or no title at all.
  String get displayTitle => titleAr ?? titleEn ?? 'Chapter $chapterNumber';
}
