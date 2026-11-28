import 'hadith.dart';

/// The rules that decide which of a hadith's stored columns are shown as
/// what on the reading page — kept here, as plain functions over [Hadith],
/// so each one can be checked against the real `assets/hadith.db` (see
/// `hadith_metadata_test.dart`) rather than only against hand-typed rows.
///
/// None of these invent data: each either passes a stored value through
/// unchanged, splits it at a boundary the data itself marks, or declines
/// (returns null / false) when the data doesn't say.

/// The letter suffix sunnah.com prints after [hadith]'s number in its
/// reference — `"a"` for "Sahih Muslim 8a", `"b, c"` for "Sahih Muslim
/// 884b, c", `""` for a bare "Sahih Muslim 8" — or null when the reference
/// doesn't end in that number at all ("Jami` at-Tirmidhi 457, 458", or a
/// hadith with no number).
String? variantSuffixOf(Hadith hadith) {
  final number = hadith.hadithNumber;
  if (number == null) return null;
  final match = RegExp(
    '(?<![0-9])$number\\s*([a-z](?:\\s*,\\s*[a-z])*)?\\s*\$',
  ).firstMatch(hadith.reference);
  if (match == null) return null;
  return match.group(1) ?? '';
}

/// Whether [a] and [b] are two of sunnah.com's own lettered narrations of
/// one hadith (Sahih Muslim 8a/8b, Sahih al-Bukhari 402/402b) — the only
/// hadith-to-hadith relationship `assets/hadith.db` actually records. It has
/// no cross-book "also narrated by" index: that apparatus was never scraped.
///
/// Sharing a chapter and a number is not enough on its own. Checked against
/// the bundled data, a number can repeat inside one chapter for two
/// unrelated hadiths: Sunan Ibn Majah 1928 is printed twice, once for a
/// hadith on coitus interruptus and once for one on marrying a wife's aunt;
/// Muwatta Malik's 525 likewise names two separate reports. What marks a
/// real variant group is the letter sunnah.com adds to tell its members
/// apart, so at least one of the pair must carry one.
bool areLetteredVariants(Hadith a, Hadith b) {
  if (a.id == b.id) return false;
  if (a.bookId != b.bookId || a.chapterId != b.chapterId) return false;
  if (a.hadithNumber == null || a.hadithNumber != b.hadithNumber) return false;
  final suffixA = variantSuffixOf(a);
  final suffixB = variantSuffixOf(b);
  if (suffixA == null || suffixB == null) return false;
  return suffixA.isNotEmpty || suffixB.isNotEmpty;
}

/// [hadith]'s stored grade, split at the grader sunnah.com names in
/// trailing parentheses — "Sahih (Darussalam)" reads as [verdict] "Sahih"
/// by [grader] "Darussalam". Both are verbatim substrings of the stored
/// value; a grade with no trailing parenthetical keeps it whole as
/// [verdict] with no [grader] — as does an Arabic one, whose parentheses
/// quote the hadith ("صحيح، وقوله ( … )"), never name a grader.
class HadithGrade {
  final String verdict;
  final String? grader;

  const HadithGrade({required this.verdict, required this.grader});

  /// Null when [hadith] carries no grade — Sahih al-Bukhari, Sahih Muslim,
  /// Muwatta Malik and Sunan ad-Darimi never do in this data. No grade is
  /// ever inferred here; the حكم sheet shows الصحيحان's own verdict apart,
  /// see [isSahihayn].
  static HadithGrade? of(Hadith hadith) {
    final stored = hadith.grade?.trim();
    if (stored == null || stored.isEmpty) return null;
    final match = RegExp(r'^(.*\S)\s*\(([^()]+)\)\s*$').firstMatch(stored);
    if (match == null || match.group(2)!.contains(RegExp('[ء-ي]'))) {
      return HadithGrade(verdict: stored, grader: null);
    }
    return HadithGrade(
      verdict: match.group(1)!,
      grader: match.group(2)!.trim(),
    );
  }
}

/// Whether [bookSlug] is one of الصحيحان — Sahih al-Bukhari and Sahih
/// Muslim, whose every connected hadith the Ummah holds صحيح by the
/// collection itself. The حكم sheet shows that verdict as the collection's,
/// never as a grader's; no other book gets one.
bool isSahihayn(String bookSlug) =>
    bookSlug == 'bukhari' || bookSlug == 'muslim';

/// How each collection's compiler opens his own remark, as
/// `tool/build_hadith_db.py`'s `_COMPILER_NOTE_RE` found it — keyed by
/// [HadithBook.slug].
final Map<String, RegExp> _compilerNoteOpenings = {
  'abudawud': RegExp(r"^Abu\s+Da['’]?w?ud\s+said", caseSensitive: false),
  'tirmidhi': RegExp(r"^Abu\s+[`'’]?Eisa\b", caseSensitive: false),
  'nasai': RegExp(r"^An-Nasa['’]?i\s+said", caseSensitive: false),
  'ibnmajah': RegExp(r'^Ibn\s+Majah\s+said', caseSensitive: false),
  'ahmad': RegExp(r'^Ahmad\s+said', caseSensitive: false),
  'darimi': RegExp(r'^Ad-Darimi\s+said', caseSensitive: false),
};

/// [hadith]'s [Hadith.note] when it really is its compiler's own remark
/// ("Abu Dawud said: …" in Sunan Abi Dawud), else null.
///
/// The build split that column off the translation at any "`<name>` said:",
/// and checked against the bundled data most "Malik said:" splits landed
/// mid-name — Sunan Ibn Majah 32's translation ends "It was narrated that
/// Anas bin" and its "note" carries on "Malik said: …". Those are the
/// hadith's own wording, not commentary; [translationOf] puts them back.
String? compilerNoteOf(Hadith hadith, String bookSlug) {
  final note = hadith.note?.trim();
  if (note == null || note.isEmpty) return null;
  final opening = _compilerNoteOpenings[bookSlug];
  if (opening == null || !opening.hasMatch(note)) return null;
  return note;
}

/// [hadith]'s English translation as sunnah.com printed it: the stored
/// translation, with any [Hadith.note] that isn't a compiler's remark (see
/// [compilerNoteOf]) rejoined after it — both halves verbatim, in their
/// original order. Null when there is no English at all.
String? translationOf(Hadith hadith, String bookSlug) {
  final translation = hadith.translationText;
  final note = hadith.note?.trim();
  if (note == null ||
      note.isEmpty ||
      compilerNoteOf(hadith, bookSlug) != null) {
    return translation;
  }
  if (translation == null || translation.trim().isEmpty) return note;
  return '${translation.trimRight()} $note';
}
