import 'package:flutter/foundation.dart';

/// One hadith, read from `assets/hadith.db`'s `hadith` table — Arabic text,
/// an English translation where sunnah.com has one, the narrator, its
/// reference, and a grading where the collection carries one (Sahih
/// al-Bukhari/Muslim don't; most of the other seven do).
@immutable
class Hadith {
  final int id;
  final int bookId;
  final int chapterId;

  /// The باب this hadith sits under — null in a Kitab with no Baabs (all of
  /// Malik but Kitab 42, Ahmad, Darimi) and for the few hadith sunnah.com
  /// places before a Kitab's first Baab heading.
  final int? baabId;

  /// **The** hadith number, as every screen shows it, as `HadithTakhrij`
  /// cites it, and what a number search matches on — the collection's own
  /// overall number (e.g. "Sahih al-Bukhari 1"), the one printed in every
  /// scholarly reference and the one a reader who already knows a hadith
  /// recognizes.
  ///
  /// Not a smooth 1..n count for every book — a handful of collections
  /// (Muwatta Malik's ~61 chapters, most visibly) restart it at each chapter
  /// boundary, and sunnah.com itself groups a narration repeated verbatim
  /// under one number rather than minting a new one (Sahih Muslim's 421a,
  /// 421b, 421c share 421). It stays the canonical number regardless: unlike
  /// [inBookReference]'s own count, it is the number that exists outside
  /// this app at all.
  final int? hadithNumber;
  final String reference;

  /// This hadith's raw "Book N, Hadith M" position exactly as sunnah.com's
  /// own chapter page prints it — an app-internal artifact of how
  /// `tool/build_hadith_db.py` parsed that page (1..n within a chapter, no
  /// resets, no letters), not a number anyone outside this app has seen.
  /// Kept as data rather than dropped, but never shown or matched on: see
  /// [hadithNumber].
  final String? inBookReference;
  final String? narrator;
  final String arabicText;
  final String? translationText;
  final String? grade;

  /// The chain-of-transmission portion of [arabicText], split off at build
  /// time wherever the matn is quoted (see `tool/build_hadith_db.py`'s
  /// `split_sanad_matn`) — the exact same source text, just separated from
  /// the saying it leads into. Null when no quote boundary was found (e.g.
  /// Musnad Ahmad never quotes its matn), not a missing/unscraped value.
  final String? sanadText;

  /// A compiler's own editorial aside appended to the English translation
  /// on sunnah.com (e.g. "Abu Dawud said: ..."), split out at build time
  /// (see `tool/build_hadith_db.py`'s `split_translation_note`) so it isn't
  /// buried inside [translationText]. Null for the vast majority of
  /// hadith, which simply carry no such note.
  final String? note;

  /// The identity that survives a rebuild of `assets/hadith.db` — sunnah.com's
  /// own permalink for this hadith ("bukhari:402b", see
  /// `tool/hadith_keys.py`). [id] is only the row's insertion order: what
  /// user data must be keyed on to never drift onto another hadith. Null
  /// only in a database built before keys existed.
  final String? hadithKey;

  const Hadith({
    required this.id,
    required this.bookId,
    required this.chapterId,
    this.baabId,
    required this.hadithNumber,
    required this.reference,
    required this.inBookReference,
    required this.narrator,
    required this.arabicText,
    required this.translationText,
    required this.grade,
    this.sanadText,
    this.note,
    this.hadithKey,
  });
}
