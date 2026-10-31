import 'dart:math' as math;
import 'dart:typed_data';

import 'hifz_word.dart';

/// Follows a recitation through its expected words, given the streaming
/// recogniser's text so far.
///
/// Letters, not words, are aligned (an edit-distance table with a free end on
/// the expected side), so the recogniser splitting or merging words —
/// "فِيهِكَلِّمُ" for "فيه هدى لل…" — does not throw the alignment off. Greedy
/// CTC output never changes once emitted, so the table only ever grows: each
/// new letter adds one row.
///
/// The table is kept to a window of [windowWords] words; once the reader is
/// well into it, the words behind them are committed and the window slides
/// forward, so a whole Surah costs no more memory than one window.
///
/// A reader who slips goes back and says it again — the word, the phrase,
/// or the ayah from its start. The alignment may jump back to the start of
/// any word already passed, for one letter's cost ([_WindowAligner.jumpCost]),
/// and what is said after the jump replaces what came before it: the slip
/// is forgotten, the correction counts. Without the jump the repeated
/// letters would be read as the words that follow.
///
/// This is the Dart port of `matching/matcher.py` in the quran-Asr folder,
/// the jump back being this port's own.
class RecitationMatcher {
  final List<HifzWord> words;
  final int windowWords;
  final double acceptRatio;
  final double unclearRatio;

  final List<HifzWordResult> _committed = [];
  late _WindowAligner _window;

  /// Every letter the recogniser produced, and how many the current window
  /// has consumed (the window started at [_windowLetterStart]).
  final StringBuffer _letters = StringBuffer();
  int _lettersFed = 0;
  int _windowLetterStart = 0;

  RecitationMatcher(
    this.words, {
    this.windowWords = 40,
    this.acceptRatio = 0.75,
    this.unclearRatio = 0.4,
  }) {
    _window = _newWindow(0);
  }

  /// Pass the full recogniser text so far; only new letters are processed.
  void update(String asrText) {
    final letters = hifzLetters(asrText);
    if (letters.length <= _lettersFed) return;
    _letters.write(letters.substring(_lettersFed));
    _lettersFed = letters.length;
    _feedWindow();
  }

  void _feedWindow() {
    final all = _letters.toString();
    final consumed = _windowLetterStart + _window.lettersFed;
    for (var i = consumed; i < all.length; i++) {
      _window.addLetter(all.codeUnitAt(i));
      _maybeSlide();
    }
  }

  /// Commits the words well behind the reader and restarts the window at the
  /// first uncommitted one, fed with the letters aligned from that point on.
  void _maybeSlide() {
    final w = _window;
    if (w.isLast) return;
    final frontier = w.frontierWord();
    final stalled = w.lettersFed > 8 * w.letterCount + 200;
    if (frontier < w.words.length - 8 && !stalled) return;
    final keep = stalled ? frontier : math.max(0, frontier - 4);
    if (keep <= 0) return;
    final (results, lettersUsed) = w.commitBefore(keep);
    _committed.addAll(results);
    _windowLetterStart += lettersUsed;
    final pendingLetters = w.lettersFed - lettersUsed;
    _window = _newWindow(_committed.length);
    final all = _letters.toString();
    for (var i = 0; i < pendingLetters; i++) {
      _window.addLetter(all.codeUnitAt(_windowLetterStart + i));
    }
  }

  _WindowAligner _newWindow(int start) {
    final end = math.min(words.length, start + windowWords);
    return _WindowAligner(
      words.sublist(start, end),
      isLast: end == words.length,
      acceptRatio: acceptRatio,
      unclearRatio: unclearRatio,
    );
  }

  /// One result per word of the block, in order.
  List<HifzWordResult> results() {
    final out = <HifzWordResult>[..._committed, ..._window.results()];
    for (var k = out.length; k < words.length; k++) {
      out.add(HifzWordResult(words[k], HifzWordStatus.pending));
    }
    return out;
  }
}

/// The incremental alignment table over one window of words.
class _WindowAligner {
  final List<HifzWord> words;
  final bool isLast;
  final double acceptRatio;
  final double unclearRatio;

  /// What going back to say a word again costs: one letter's worth, so a
  /// reader reciting straight on never takes it, while a correction beats
  /// reading the repeated letters as the words after.
  static const int jumpCost = 1;

  late final Int32List _expected; // letter codes
  late final Int32List _wordOf; // word index of each letter
  late final Int32List _skipCost; // 0 for optional words' letters, else 1
  late final List<bool> _wordStart; // whether a letter opens its word
  final List<Int32List> _rows = [];

  /// Per row, the column each cell jumped back from, or -1; null for a row
  /// with no jump in it.
  final List<Int32List?> _jumps = [];
  final List<int> _fed = [];

  _WindowAligner(
    this.words, {
    required this.isLast,
    required this.acceptRatio,
    required this.unclearRatio,
  }) {
    final codes = <int>[], owner = <int>[], skip = <int>[];
    for (var k = 0; k < words.length; k++) {
      for (final c in words[k].letters.codeUnits) {
        codes.add(c);
        owner.add(k);
        skip.add(words[k].optional ? 0 : 1);
      }
    }
    _expected = Int32List.fromList(codes);
    _wordOf = Int32List.fromList(owner);
    _skipCost = Int32List.fromList(skip);
    _wordStart = [
      for (var j = 0; j < owner.length; j++) j == 0 || owner[j - 1] != owner[j],
    ];
    final row0 = Int32List(codes.length + 1);
    for (var j = 1; j <= codes.length; j++) {
      row0[j] = row0[j - 1] + _skipCost[j - 1];
    }
    _rows.add(row0);
    _jumps.add(null);
  }

  int get letterCount => _expected.length;
  int get lettersFed => _fed.length;

  void addLetter(int ch) {
    final prev = _rows.last;
    final n = _expected.length;
    final d = Int32List(n + 1);
    Int32List? jumps;

    // The best place already reached at or past each column, for a jump
    // back from there.
    final aheadCost = Int32List(n + 2)..[n + 1] = 1 << 30;
    final aheadAt = Int32List(n + 2)..[n + 1] = -1;
    for (var j = n; j >= 0; j--) {
      final takeThis = prev[j] < aheadCost[j + 1];
      aheadCost[j] = takeThis ? prev[j] : aheadCost[j + 1];
      aheadAt[j] = takeThis ? j : aheadAt[j + 1];
    }

    d[0] = prev[0] + 1; // an extra letter before the first expected one
    for (var j = 1; j <= n; j++) {
      final sub = _expected[j - 1] == ch ? 0 : 1;
      var best = prev[j - 1] + sub; // match / substitute
      final extra = prev[j] + 1; // extra recited letter
      if (extra < best) best = extra;
      final skip = d[j - 1] + _skipCost[j - 1]; // expected letter skipped
      if (skip < best) best = skip;
      // Back to the start of a word already passed, saying it again — its
      // first letter said right, as going back to fix a slip is.
      if (_wordStart[j - 1] && sub == 0 && aheadAt[j] >= 0) {
        final again = aheadCost[j] + jumpCost;
        if (again < best) {
          best = again;
          jumps ??= Int32List(n + 1)..fillRange(0, n + 1, -1);
          jumps[j] = aheadAt[j];
        }
      }
      d[j] = best;
    }
    _rows.add(d);
    _jumps.add(jumps);
    _fed.add(ch);
  }

  /// Best end column of the last row; ties go to the furthest one.
  int _bestEnd() {
    final last = _rows.last;
    var bestJ = last.length - 1;
    for (var j = last.length - 1; j >= 0; j--) {
      if (last[j] < last[bestJ]) bestJ = j;
    }
    return bestJ;
  }

  /// Per expected letter: 0 untouched, 1 matched, 2 substituted, 3 skipped;
  /// plus how many recited letters were consumed through each one.
  ///
  /// Walked from the end, so after a jump back the letters said last are
  /// met first: a letter keeps that later state, and what came before the
  /// jump cannot overwrite it.
  (int, Int8List, Int32List) _traceback() {
    final n = _expected.length;
    final state = Int8List(n);
    final through = Int32List(n);
    void mark(int col, int value, int consumed) {
      if (state[col] != 0) return;
      state[col] = value;
      through[col] = consumed;
    }

    var i = _fed.length;
    var j = _bestEnd();
    final endJ = j;
    while (i > 0 && j > 0) {
      final cur = _rows[i][j];
      final ch = _fed[i - 1];
      final same = _expected[j - 1] == ch;
      final from = _jumps[i]?[j] ?? -1;
      if (from >= 0 && same && cur == _rows[i - 1][from] + jumpCost) {
        mark(j - 1, 1, i);
        i--;
        j = from;
      } else if (cur == _rows[i - 1][j - 1] + (same ? 0 : 1)) {
        mark(j - 1, same ? 1 : 2, i);
        i--;
        j--;
      } else if (cur == _rows[i - 1][j] + 1) {
        i--;
      } else {
        mark(j - 1, 3, i);
        j--;
      }
    }
    while (j > 0) {
      mark(j - 1, 3, 0);
      j--;
    }
    return (endJ, state, through);
  }

  int frontierWord() {
    if (_fed.isEmpty) return 0;
    final endJ = _bestEnd();
    return endJ > 0 ? _wordOf[endJ - 1] : 0;
  }

  List<HifzWordResult> results() {
    if (_fed.isEmpty) {
      return [for (final w in words) HifzWordResult(w, HifzWordStatus.pending)];
    }
    final (endJ, state, _) = _traceback();
    return _resultsFrom(endJ, state, words.length);
  }

  /// Results for words before [keep], and how many recited letters they used.
  (List<HifzWordResult>, int) commitBefore(int keep) {
    final (endJ, state, through) = _traceback();
    final results = _resultsFrom(endJ, state, keep);
    var lastLetter = -1;
    for (var j = 0; j < _wordOf.length && _wordOf[j] < keep; j++) {
      lastLetter = j;
    }
    final used = lastLetter < 0 ? 0 : through[lastLetter];
    return (results, used);
  }

  List<HifzWordResult> _resultsFrom(int endJ, Int8List state, int count) {
    final frontier = endJ > 0 ? _wordOf[endJ - 1] : 0;
    final out = <HifzWordResult>[];
    var j0 = 0;
    for (var k = 0; k < count; k++) {
      final w = words[k];
      final total = w.letters.length;
      var matched = 0, subs = 0, skips = 0;
      for (var j = j0; j < j0 + total; j++) {
        switch (state[j]) {
          case 1:
            matched++;
          case 2:
            subs++;
          case 3:
            skips++;
        }
      }
      final lastIndex = j0 + total; // one past this word's last letter
      j0 += total;

      if (w.optional && matched == 0 && skips == total) {
        out.add(
          HifzWordResult(
            w,
            k <= frontier
                ? HifzWordStatus.skippedOptional
                : HifzWordStatus.pending,
          ),
        );
        continue;
      }
      if (k > frontier) {
        out.add(HifzWordResult(w, HifzWordStatus.pending));
        continue;
      }
      if (k == frontier && endJ < lastIndex && matched < total) {
        out.add(HifzWordResult(w, HifzWordStatus.current));
        continue;
      }
      final ratio = total == 0 ? 1.0 : matched / total;
      final HifzWordStatus status;
      if (ratio >= acceptRatio) {
        status = HifzWordStatus.correct;
      } else if (ratio >= unclearRatio) {
        status = HifzWordStatus.unclear;
      } else if (subs >= skips) {
        status = HifzWordStatus.wrong;
      } else {
        status = HifzWordStatus.missed;
      }
      out.add(HifzWordResult(w, status));
    }
    return out;
  }
}
