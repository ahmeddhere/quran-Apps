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

  /// The further numbers of an entry the edition prints as several hadiths
  /// joined into one ("3993، 3994"), comma-separated in the order the
  /// edition gives them ("3994", "953,955") — what
  /// `tool/build_hadith_db_books9.py` stores past the first of its
  /// `HadethNumbers`, which is [hadithNumber]. Null for the usual entry of
  /// one number. Read through [hadithNumbers], never on its own.
  ///
  /// (A database built by the older `tool/build_hadith_db.py` held
  /// sunnah.com's "Book N, Hadith M" here instead; [hadithNumbers] ignores
  /// anything that is not a plain list of numbers.)
  final String? inBookReference;

  static final RegExp _numberList = RegExp(r'^\s*\d+(\s*,\s*\d+)*\s*$');

  /// Every number this entry carries, exactly as stored and in the stored
  /// order: [hadithNumber], then those of the hadiths joined to it (see
  /// [inBookReference]). Empty for a hadith with no number.
  List<int> get hadithNumbers {
    final first = hadithNumber;
    if (first == null) return const [];
    final more = inBookReference;
    if (more == null || !_numberList.hasMatch(more)) return [first];
    return [first, for (final n in more.split(',')) int.parse(n.trim())];
  }

  /// Whether [number] is one of [hadithNumbers] — so looking up 3994 finds
  /// the entry it is joined into, numbered 3993.
  bool hasNumber(int number) => hadithNumbers.contains(number);

  /// [hadithNumbers] as printed: "3993" or, for joined hadiths,
  /// "3993، 3994" ([separator] between them). Null with no number.
  String? numberLabel({String separator = '، '}) {
    final numbers = hadithNumbers;
    return numbers.isEmpty ? null : numbers.join(separator);
  }

  /// [reference] with every number of a joined entry — "Sahih al-Bukhari
  /// 3993, 3994" — for showing, sharing and copying. [reference] itself,
  /// as stored, still names only the first.
  String get citation {
    final numbers = hadithNumbers;
    if (numbers.length < 2) return reference;
    return '$reference, ${numbers.skip(1).join(', ')}';
  }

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

  /// Where the printed edition has it, "volume/page" ("1/6").
  final String? volumePage;

  /// What kind of report it is, as the edition classes it — مرفوع, موقوف,
  /// أثر مقطوع, قدسي.
  final String? hadithType;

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
    this.volumePage,
    this.hadithType,
  });
}
