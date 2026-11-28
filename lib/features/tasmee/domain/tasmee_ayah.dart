import '../../audio/domain/ayah_position.dart';
import '../../hifz/domain/hifz_lesson.dart';
import '../../hifz/domain/hifz_word.dart';
import '../../subac/domain/subac_recall.dart';

/// One ayah of a Tasmee' session: the rules of reciting it from memory, word
/// by word, in order.
///
///  * A word said right appears (green) — but only in order: past a word the
///    reader got wrong, nothing more appears, even words heard right, until
///    that word is said right.
///  * A word got wrong (or not remembered) keeps its cover, tinted red —
///    yellow when only close — and the reader goes on from it.
///  * The second time the same word is not right, it is given as a hint
///    (shown, red) — or, if it was close, accepted (yellow) — and the reader
///    goes on from the word after it.
///
/// The mic is given [listenWords]: the whole ayah, the words already done
/// made optional — so after a mistake the reader may go on from the word,
/// or start the ayah over, and neither counts against them. Results come
/// back one per word of [words], and word indexes here are positions in it.
class TasmeeAyah {
  /// Times a word may be missed before it is given as a hint.
  static const int missesBeforeHint = 2;

  final AyahPosition ayah;
  final List<HifzWord> words;

  /// Words before this are done with (right, close, or hinted).
  int cursor = 0;

  /// Words past [cursor] heard right, in order, in the try going on.
  int _live = 0;

  /// The word the reader last stumbled on, and how it went; null once it is
  /// passed.
  int? _stumble;
  HifzWordStatus? _stumbleStatus;

  /// How many times each word has not been right.
  final Map<int, int> misses = {};

  /// Words given as a hint after [missesBeforeHint] misses.
  final Set<int> hinted = {};

  /// Words accepted as close after [missesBeforeHint] tries.
  final Set<int> close = {};

  /// Whether the session has moved on from this ayah.
  bool settled = false;

  /// Which try at the whole ayah this is: 1, then one more each time it is
  /// recited again for too many mistakes.
  final int attempt;

  TasmeeAyah(this.ayah, this.words, {this.attempt = 1});

  bool get finished => cursor >= words.length;

  /// Mistakes in this ayah so far: every miss, on any word.
  int get mistakeCount => misses.values.fold(0, (sum, n) => sum + n);

  /// Whether the try going on has heard every word left, in order.
  bool get allHeard => cursor + _live >= words.length;

  /// Whether the word the reader is at — the next one not yet said right —
  /// has been missed before.
  bool get atMissedWord {
    var i = cursor + _live;
    while (i < words.length && words[i].optional) {
      i++;
    }
    return misses.containsKey(i);
  }

  /// What the mic listens for: every word, the ones before [cursor] —
  /// already done — optional, as the basmala is: saying them again (going
  /// back to the start of the ayah) costs nothing, and neither does going on
  /// straight from [cursor].
  List<HifzWord> get listenWords => [
    for (var i = 0; i < words.length; i++)
      if (i < cursor && !words[i].optional)
        HifzWord(
          index: words[i].index,
          display: words[i].display,
          letters: words[i].letters,
          surah: words[i].surah,
          ayah: words[i].ayah,
          position: words[i].position,
          optional: true,
        )
      else
        words[i],
  ];

  /// Opens a try: nothing heard yet.
  void beginTry() => _live = 0;

  /// What the mic has heard so far this try (over [listenWords]). True when
  /// a mistake is certain — a later word has been heard right past one that
  /// was not.
  bool hear(List<HifzWordResult> results) {
    final run = _run(results, cursor);
    _live = run - cursor;
    final s = _scoredFrom(results, run);
    if (s >= results.length) return false;
    if (results[s].status == HifzWordStatus.current) return false;
    for (var j = s + 1; j < results.length; j++) {
      if (!results[j].word.optional &&
          results[j].status == HifzWordStatus.correct) {
        return true;
      }
    }
    return false;
  }

  /// Ends a try with its final results (over [listenWords]; words not
  /// reached count as missed): moves [cursor] past what was said right in
  /// order, and counts a miss on the word it stopped at — the second, a hint.
  void endTry(List<HifzWordResult> results) {
    final finals = HifzLessonRules.finalize(results);
    final run = _run(finals, cursor);
    final s = _scoredFrom(finals, run);
    _live = 0;
    if (s >= finals.length) {
      cursor = words.length;
      _stumble = null;
      return;
    }
    cursor = run;
    final index = s;
    final status = finals[s].status;
    final n = misses[index] = (misses[index] ?? 0) + 1;
    if (n < missesBeforeHint) {
      _stumble = index;
      _stumbleStatus = status;
      return;
    }
    if (status == HifzWordStatus.unclear) {
      close.add(index);
    } else {
      hinted.add(index);
    }
    cursor = index + 1;
    _stumble = null;
  }

  /// Where the words from [from] on that are done in order end: right, or
  /// optional ones (the basmala) followed by a right word.
  static int _run(List<HifzWordResult> results, int from) {
    var n = from;
    while (n < results.length) {
      if (results[n].word.optional) {
        var k = n;
        while (k < results.length && results[k].word.optional) {
          k++;
        }
        if (k < results.length && results[k].status != HifzWordStatus.correct) {
          break;
        }
        n = k;
        continue;
      }
      if (results[n].status != HifzWordStatus.correct) break;
      n++;
    }
    return n;
  }

  /// The first non-optional word at or after [from].
  static int _scoredFrom(List<HifzWordResult> results, int from) {
    var s = from;
    while (s < results.length && results[s].word.optional) {
      s++;
    }
    return s;
  }

  bool _scored(int i) => !words[i].optional && words[i].position > 0;

  /// Whether word [i] can be read on the page.
  bool isShown(int i) =>
      settled || !_scored(i) || i < cursor + _live || hinted.contains(i);

  /// The colour word [i] wears — on its text once shown, on its cover while
  /// hidden — or null for none.
  HifzWordStatus? markOf(int i) {
    if (!_scored(i)) return null;
    if (hinted.contains(i)) return HifzWordStatus.wrong;
    if (close.contains(i)) return HifzWordStatus.unclear;
    if (i < cursor + _live) return HifzWordStatus.correct;
    if (i == _stumble) {
      return _stumbleStatus == HifzWordStatus.unclear
          ? HifzWordStatus.unclear
          : HifzWordStatus.wrong;
    }
    return null;
  }

  /// Null until [settled]: right with no slip, right after a slip (or on a
  /// repeat of the whole ayah), or a word had to be given.
  SubacRecallGrade? get grade {
    if (!settled) return null;
    if (hinted.isNotEmpty) return SubacRecallGrade.hinted;
    return misses.isEmpty && attempt == 1
        ? SubacRecallGrade.good
        : SubacRecallGrade.fixed;
  }

  /// The ring's colour in the shared page marks' terms.
  HifzAyahGrade? get ring => switch (grade) {
    SubacRecallGrade.good => HifzAyahGrade.good,
    SubacRecallGrade.fixed => HifzAyahGrade.retried,
    SubacRecallGrade.hinted => HifzAyahGrade.weak,
    null => null,
  };
}
