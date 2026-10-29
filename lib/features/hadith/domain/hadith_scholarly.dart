import 'package:flutter/foundation.dart';

import 'hadith.dart';

/// The scholarly apparatus `assets/hadith.db` carries beside each hadith,
/// read from the `sunnah_*` tables (`tool/sunnah_web.py`): the narrator
/// chain, narrator profiles, sunnah.com's gradings and the hadiths it
/// groups with this one. Every value is a stored one, never inferred.

/// One link of a hadith's chain — `sunnah_narrator_ahadith`, in chain
/// order ([position] 1 is the narrator nearest the compiler).
@immutable
class HadithChainLink {
  final int position;
  final int narratorId;

  /// The name as the hadith's own text writes it, vocalized.
  final String? nameAsWritten;

  /// sunnah.com's full name for the narrator ("سليمان بن حرب الواشحي").
  final String? nameCanonical;

  /// The narrator's profile — null for the few narrators sunnah.com has no
  /// page for.
  final NarratorProfile? profile;

  const HadithChainLink({
    required this.position,
    required this.narratorId,
    required this.nameAsWritten,
    required this.nameCanonical,
    required this.profile,
  });

  /// The best name the data holds for this link.
  String get displayName =>
      profile?.name ?? nameCanonical ?? nameAsWritten ?? '';
}

/// A narrator's profile — `sunnah_narrators`.
@immutable
class NarratorProfile {
  final int narratorId;
  final String? name;
  final String? nameEn;
  final String? lineage;
  final String? kunya;

  /// Ibn Hajar's طبقة (1 = the Companions), as sunnah.com gives it.
  final int? generation;
  final String? deathYear;

  /// The jarh wa ta'dil verdict ("ثقة"), and sunnah.com's English for it.
  final String? reliabilityLabel;
  final String? reliabilityLabelEn;
  final String? residence;
  final bool inBukhari;
  final bool inMuslim;

  /// sunnah.com's reliability tier, 1 (trustworthy) to 5 (accused of
  /// fabrication) — what colours the verdict.
  final int? reliabilityTier;

  /// النسب والنسبة, اللقب and an alternative name, as sunnah.com gives them.
  final String? nasab;
  final String? epithet;
  final String? altName;

  const NarratorProfile({
    required this.narratorId,
    required this.name,
    required this.nameEn,
    required this.lineage,
    required this.kunya,
    required this.generation,
    required this.deathYear,
    required this.reliabilityLabel,
    required this.reliabilityLabelEn,
    required this.residence,
    required this.inBukhari,
    required this.inMuslim,
    this.reliabilityTier,
    this.nasab,
    this.epithet,
    this.altName,
  });

  /// A Companion by the same rule [classifyRelated] uses.
  bool get isCompanion =>
      generation == 1 && companionLabels.contains(reliabilityLabel);
}

/// One critic's verdict on a narrator — `sunnah_narrator_critic_opinions`.
@immutable
class NarratorCriticOpinion {
  final String? critic;
  final String? opinion;

  const NarratorCriticOpinion({required this.critic, required this.opinion});
}

/// One grading as sunnah.com prints it — `sunnah_hadith_grades`, with its
/// Arabic verdict and grader where the page gives them.
@immutable
class SunnahGrade {
  final String? gradeEn;
  final String? gradedByEn;
  final String? gradeAr;
  final String? gradedByAr;

  const SunnahGrade({
    required this.gradeEn,
    required this.gradedByEn,
    required this.gradeAr,
    required this.gradedByAr,
  });
}

/// How a related narration stands to the hadith being read, by the
/// Companion each chain ends at — read only where both chains name exactly
/// one Companion (`sunnah_narrators.generation` 1, labelled صحابي/صحابية/
/// صحابي صغير). Anything less certain stays [unclassified].
enum RelatedNarrationKind {
  /// Same Companion, another chain: متابعة.
  mutabaah,

  /// Another Companion, the same report: شاهد.
  shahid,

  /// A Companion missing or uncertain on either side, or a narration in a
  /// collection this app doesn't hold.
  unclassified,
}

/// A narration sunnah.com lists with the hadith being read —
/// `sunnah_cluster_hadith`, or one of its own lettered variants.
@immutable
class RelatedNarration {
  /// The row in this database, or null for a collection the app doesn't
  /// hold (Ibn Hibban, al-Mustadrak, …) — shown, but nothing to open.
  final Hadith? hadith;

  /// sunnah.com's reference for it ("Sahih Ibn Hibban Book 8, Hadith 1084").
  final String reference;
  final RelatedNarrationKind kind;

  const RelatedNarration({
    required this.hadith,
    required this.reference,
    required this.kind,
  });
}

/// The labels that make a generation-1 narrator a Companion for
/// [RelatedNarrationKind]: "مختلف في صحبته" and "له رؤية" are left out on
/// purpose — a disputed Companion classifies nothing.
const Set<String> companionLabels = {'صحابي', 'صحابية', 'صحابي صغير'};

/// [hadithCompanions] and [relatedCompanions] — each hadith key's set of
/// Companion narrator ids — decide [RelatedNarrationKind]: exactly one on
/// both sides, the same one or not.
RelatedNarrationKind classifyRelated(
  Set<int>? hadithCompanions,
  Set<int>? relatedCompanions,
) {
  if (hadithCompanions == null || relatedCompanions == null) {
    return RelatedNarrationKind.unclassified;
  }
  if (hadithCompanions.length != 1 || relatedCompanions.length != 1) {
    return RelatedNarrationKind.unclassified;
  }
  return hadithCompanions.single == relatedCompanions.single
      ? RelatedNarrationKind.mutabaah
      : RelatedNarrationKind.shahid;
}

/// What the Hadith reader's study tools hold for one hadith — what the
/// tools bar shows as counts, and dims a tool by when it holds nothing.
@immutable
class HadithToolSummary {
  /// Related narrations, and how many of them are متابعات / شواهد.
  final int related;
  final int mutabaat;
  final int shawahid;

  /// Narrators in the structured chain (0 when there is none).
  final int chain;

  /// Whether رواة has anything at all — a chain, or the text's own sanad
  /// or narrator line.
  final bool hasRawah;
  final bool hasGrade;
  final bool hasSharh;

  const HadithToolSummary({
    required this.related,
    required this.mutabaat,
    required this.shawahid,
    required this.chain,
    required this.hasRawah,
    required this.hasGrade,
    required this.hasSharh,
  });
}

/// What sunnah.com prints after the hadith that the stored text left out
/// (`sunnah_hadith_text`) — the rest of the narration ("قالت عائشة …"),
/// other narrators' wordings, and the compiler's own words ("قال أبو عيسى
/// …") — and an English translation where the stored row has none. See
/// [splitCompilerRemark] for telling the narration from the compiler.
@immutable
class HadithFullText {
  final String? arabicAfter;
  final String? englishFull;

  const HadithFullText({required this.arabicAfter, required this.englishFull});

  static const HadithFullText none = HadithFullText(
    arabicAfter: null,
    englishFull: null,
  );
}

/// [HadithFullText.arabicAfter] split where its compiler's own remark
/// begins: [narration] is everything before (shown as part of the hadith),
/// [compilerRemark] that remark to the end (shown once, in شرح). Both are
/// verbatim slices of the stored text; either may be null.
typedef HadithTextTail = ({String? narration, String? compilerRemark});

/// How each compiler's own words open, keyed by `HadithBook.slug` — his
/// name or kunya in "قال …", and at-Tirmidhi's grading and "وفي الباب"
/// formulas — undiacritized. Only these confirm a remark is the
/// compiler's; a narrator's or transmitter's addition (al-Bukhari's "تابعه
/// …", al-Qattan's "قال أبو الحسن" in Ibn Majah) is not, so it stays with
/// the narration. Muslim, Malik and Ahmad have no such formula in the data.
const Map<String, List<String>> _compilerRemarkOpenings = {
  'bukhari': ['قال أبو عبد الله'],
  'abudawud': ['قال أبو داود'],
  'tirmidhi': [
    'قال أبو عيسى',
    'وفي الباب عن',
    'قال وفي الباب',
    'قال هذا حديث',
    'هذا حديث',
  ],
  'nasai': ['قال أبو عبد الرحمن'],
  'ibnmajah': ['قال ابن ماجه', 'قال أبو عبد الله'],
  'darimi': ['قال أبو محمد'],
};

/// Splits [after] — [HadithFullText.arabicAfter] of a hadith in [bookSlug] —
/// at the first of its compiler's openings (see [_compilerRemarkOpenings])
/// that starts the text or a new sentence. Without one, all of [after] is
/// narration: nothing is taken out of the hadith unless it is confirmed to
/// be the compiler speaking.
HadithTextTail splitCompilerRemark(String? after, String bookSlug) {
  // A slice with no word in it (a stray "‏.‏" before the remark) is nothing.
  String? nonEmpty(String s) {
    final trimmed = s.trim();
    return RegExp('[ء-ي]').hasMatch(trimmed) ? trimmed : null;
  }

  if (after == null) return (narration: null, compilerRemark: null);
  final openings = _compilerRemarkOpenings[bookSlug];
  if (openings == null) {
    return (narration: nonEmpty(after), compilerRemark: null);
  }

  // The text without its diacritics, tatweel and direction marks, spaces
  // collapsed — each kept character remembering where it came from.
  final marks = RegExp(
    '[ؐ-ًؚ-ٰٟۖ-ۭـ'
    '‎‏]',
  );
  final bare = StringBuffer();
  final origin = <int>[];
  var lastWasSpace = false;
  for (var i = 0; i < after.length; i++) {
    final ch = after[i];
    if (marks.hasMatch(ch)) continue;
    final space = ch.trim().isEmpty;
    if (space && lastWasSpace) continue;
    bare.write(space ? ' ' : ch);
    origin.add(i);
    lastWasSpace = space;
  }
  final text = bare.toString();

  int? start;
  for (final opening in openings) {
    final pattern = RegExp('${RegExp.escape(opening)}(?=[\\s:.,،]|\$)');
    for (final match in pattern.allMatches(text)) {
      final before = text.substring(0, match.start).trimRight();
      if (before.isEmpty || '.:"»)؟!؛'.contains(before[before.length - 1])) {
        if (start == null || match.start < start) start = match.start;
        break;
      }
    }
  }
  if (start == null) {
    return (narration: nonEmpty(after), compilerRemark: null);
  }
  final cut = origin[start];
  return (
    narration: nonEmpty(after.substring(0, cut)),
    compilerRemark: nonEmpty(after.substring(cut)),
  );
}

/// The compiler's own "وفي الباب عن …" sentence in [text] — at-Tirmidhi's
/// list of the other Companions who narrate the same — word for word, up
/// to the stop that ends it. Null when [text] has none.
String? fiAlBabSentence(String? text) {
  if (text == null) return null;
  final marks = RegExp('[ؐ-ًؚ-ٰٟۖ-ۭـ‎‏]');
  final words = text.split(RegExp(r'\s+'));
  String bare(String w) => w.replaceAll(marks, '');
  for (var i = 0; i + 1 < words.length; i++) {
    if (bare(words[i]) != 'وفي' || !bare(words[i + 1]).startsWith('الباب')) {
      continue;
    }
    final sentence = <String>[];
    for (var j = i; j < words.length; j++) {
      final word = words[j];
      final stop = word.contains('.');
      final kept = stop ? word.substring(0, word.indexOf('.')) : word;
      if (bare(kept).isNotEmpty) sentence.add(kept);
      if (stop) break;
    }
    return sentence.join(' ').trim();
  }
  return null;
}
