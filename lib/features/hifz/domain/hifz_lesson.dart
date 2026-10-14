import '../../audio/domain/ayah_position.dart';
import 'hifz_word.dart';

/// The rules of a teacher-led Hifz lesson: the teacher recites an ayah, the
/// reader repeats it, and the ayah is repeated until it is good enough or the
/// tries run out.
class HifzLessonRules {
  const HifzLessonRules._();

  /// Tries per ayah before the lesson moves on anyway.
  static const int maxTries = 3;

  /// Share of an ayah's words that must be green to pass it.
  static const double passRatio = 0.8;

  /// Share of the ayah's (non-optional) words recognised as correct.
  static double score(List<HifzWordResult> results) {
    final scored = results.where((r) => !r.word.optional).toList();
    if (scored.isEmpty) return 1;
    final correct = scored
        .where((r) => r.status == HifzWordStatus.correct)
        .length;
    return correct / scored.length;
  }

  static bool passed(List<HifzWordResult> results) =>
      score(results) >= passRatio;

  /// The results once the reader's turn is over: words never reached count
  /// as missed (an optional basmala left out stays neutral).
  static List<HifzWordResult> finalize(List<HifzWordResult> results) => [
    for (final r in results)
      if (r.status == HifzWordStatus.pending ||
          r.status == HifzWordStatus.current)
        HifzWordResult(
          r.word,
          r.word.optional
              ? HifzWordStatus.skippedOptional
              : HifzWordStatus.missed,
        )
      else
        r,
  ];

  /// Whether the reader has got through every word: the last word is no
  /// longer pending or being spoken. Their turn can then end without waiting
  /// for silence.
  static bool reachedEnd(List<HifzWordResult> results) {
    final scored = results.where((r) => !r.word.optional);
    if (scored.isEmpty) return false;
    final last = scored.last.status;
    return last != HifzWordStatus.pending && last != HifzWordStatus.current;
  }
}

/// How an ayah went, once the lesson is done with it — the colour of the
/// ring drawn round its number on the page.
enum HifzAyahGrade {
  /// Right on every try (green).
  good,

  /// Right in the end, after a weak try (yellow).
  retried,

  /// Still weak when the tries ran out (red).
  weak,
}

/// One ayah of the lesson and how the reader has done on it so far.
class HifzAyahProgress {
  final AyahPosition ayah;
  final List<HifzWord> words;

  /// Results of the latest try (all pending before the first).
  List<HifzWordResult> results;
  int tries = 0;
  bool passed = false;

  /// Whether any try on this ayah fell short.
  bool hadWeakTry = false;

  /// Whether the lesson has moved on from this ayah (or ended on it), so its
  /// [grade] is final.
  bool settled = false;

  HifzAyahProgress(this.ayah, this.words)
    : results = [
        for (final w in words) HifzWordResult(w, HifzWordStatus.pending),
      ];

  bool get finished => passed || tries >= HifzLessonRules.maxTries;

  /// Null until [settled].
  HifzAyahGrade? get grade {
    if (!settled || tries == 0) return null;
    if (!passed) return HifzAyahGrade.weak;
    return hadWeakTry ? HifzAyahGrade.retried : HifzAyahGrade.good;
  }
}
