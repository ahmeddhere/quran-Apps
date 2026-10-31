import '../../audio/domain/ayah_position.dart';
import '../../hifz/domain/hifz_lesson.dart';
import '../../hifz/domain/hifz_word.dart';

/// How a recited-from-memory ayah went — the ring round its number.
enum SubacRecallGrade {
  /// Every word right on the first try (green).
  good,

  /// Right after a second try, no hint needed (yellow).
  fixed,

  /// A word had to be shown as a hint (red).
  hinted,
}

/// One of the reader's ayahs in an AI-listened Subac session: the rules of
/// reciting it from memory, word by word.
///
///  * A word the reader says right appears (green) and stays.
///  * A word said wrong, missed, or only close stays hidden — its cover turns
///    red, or yellow when close. The wrong word itself is never shown.
///  * After the first try, any word not right means a second try.
///  * After the second, a word still close is accepted; a word still wrong or
///    missed is shown as a hint (red) and the reader has one last try.
///
/// Word indexes here are positions in [words].
class SubacRecall {
  /// Tries on one ayah: the first, a second to fix mistakes, and one last
  /// after a hint.
  static const int maxTries = 3;

  final AyahPosition ayah;
  final List<HifzWord> words;

  /// The best each word has done over the tries so far.
  final List<HifzWordStatus> _best;

  /// The try in progress, as heard so far (all pending between tries).
  List<HifzWordStatus> _live;

  /// Words shown as a hint after the second try.
  final Set<int> hinted = {};

  /// Finished tries.
  int tries = 0;

  /// Whether the session has moved on from this ayah: every word shows, and
  /// [grade] is final.
  bool settled = false;

  SubacRecall(this.ayah, this.words)
    : _best = [for (final _ in words) HifzWordStatus.pending],
      _live = [for (final _ in words) HifzWordStatus.pending];

  bool _scored(int i) => !words[i].optional && words[i].position > 0;

  /// Whether a try is open (the mic is on, or about to be). Between tries
  /// the words still to fix show how they went last time; during a try a
  /// word wears a colour only once the reader has said it *this* try — a
  /// word not reached yet shows none, and a word just said right does not
  /// keep last try's red while the recogniser catches up.
  bool _trying = false;

  /// Opens a try: clears what the last one heard.
  void beginTry() {
    _live = [for (final _ in words) HifzWordStatus.pending];
    _trying = true;
  }

  /// What the mic has heard so far this try.
  void hear(List<HifzWordResult> results) {
    for (var i = 0; i < results.length && i < _live.length; i++) {
      _live[i] = results[i].status;
    }
  }

  /// Ends a try with its final results (words not reached count as missed)
  /// and folds them into the best so far. Returns whether another try
  /// follows; on the second, hands out the hints that try earns.
  bool endTry(List<HifzWordResult> results) {
    final finals = HifzLessonRules.finalize(results);
    for (var i = 0; i < finals.length && i < _best.length; i++) {
      if (_rank(finals[i].status) > _rank(_best[i])) {
        _best[i] = finals[i].status;
      }
    }
    _live = [for (final _ in words) HifzWordStatus.pending];
    _trying = false;
    tries++;
    if (tries >= maxTries) return false;
    final open = [
      for (var i = 0; i < words.length; i++)
        if (_scored(i) && _best[i] != HifzWordStatus.correct) i,
    ];
    if (open.isEmpty) return false;
    if (tries == 1) return true;
    final wrong = [
      for (final i in open)
        if (_best[i] != HifzWordStatus.unclear) i,
    ];
    if (wrong.isEmpty) return false; // only close words left: accepted
    hinted.addAll(wrong);
    return true;
  }

  static int _rank(HifzWordStatus s) => switch (s) {
    HifzWordStatus.correct => 3,
    HifzWordStatus.unclear => 2,
    HifzWordStatus.wrong || HifzWordStatus.missed => 1,
    _ => 0,
  };

  /// Every word to be said has come right, this try or before — nothing is
  /// left to fix. A slip said again right counts: the ear takes the
  /// correction as the word.
  bool get heardAllRight =>
      [
        for (var i = 0; i < words.length; i++)
          if (_scored(i)) i,
      ].every(
        (i) =>
            _live[i] == HifzWordStatus.correct ||
            (_best[i] == HifzWordStatus.correct && !hinted.contains(i)),
      );

  /// Whether word [i] can be read on the page.
  bool isShown(int i) =>
      settled ||
      !_scored(i) ||
      hinted.contains(i) ||
      _best[i] == HifzWordStatus.correct ||
      _live[i] == HifzWordStatus.correct;

  /// The colour word [i] wears — on its text once shown, on its cover while
  /// hidden — or null for none (not yet tried).
  HifzWordStatus? markOf(int i) {
    if (!_scored(i)) return null;
    final live = _live[i];
    final best = _best[i];
    if (best == HifzWordStatus.correct || live == HifzWordStatus.correct) {
      return hinted.contains(i) ? HifzWordStatus.wrong : HifzWordStatus.correct;
    }
    if (hinted.contains(i)) return HifzWordStatus.wrong;
    // Heard this try: how it went. Not yet heard: none while the reader is
    // reciting; between tries, how it went last time, so they see what is
    // left to fix.
    final now = switch (live) {
      HifzWordStatus.unclear ||
      HifzWordStatus.wrong ||
      HifzWordStatus.missed => live,
      _ => null,
    };
    if (now != null) return now;
    if (_trying) return null;
    return switch (best) {
      HifzWordStatus.unclear ||
      HifzWordStatus.wrong ||
      HifzWordStatus.missed => best,
      _ => null,
    };
  }

  /// Null until [settled].
  SubacRecallGrade? get grade {
    if (!settled || tries == 0) return null;
    if (hinted.isNotEmpty) return SubacRecallGrade.hinted;
    return tries == 1 ? SubacRecallGrade.good : SubacRecallGrade.fixed;
  }

  /// The ring's colour in the shared page marks' terms.
  HifzAyahGrade? get ring => switch (grade) {
    SubacRecallGrade.good => HifzAyahGrade.good,
    SubacRecallGrade.fixed => HifzAyahGrade.retried,
    SubacRecallGrade.hinted => HifzAyahGrade.weak,
    null => null,
  };
}
