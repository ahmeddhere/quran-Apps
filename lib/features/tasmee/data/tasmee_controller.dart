import 'dart:async';

import 'package:clock/clock.dart';
import 'package:flutter/foundation.dart';

import '../../audio/domain/ayah_position.dart';
import '../../hifz/data/hifz_block_repository.dart';
import '../../hifz/data/hifz_controller.dart' show HifzError;
import '../../hifz/data/hifz_ear.dart';
import '../../hifz/domain/hifz_lesson.dart';
import '../../hifz/domain/hifz_word.dart';
import '../../subac/domain/subac_recall.dart';
import '../domain/tasmee_ayah.dart';

enum TasmeePhase {
  /// No session.
  idle,

  /// Asking for the mic and getting the speech model ready (downloading it
  /// the first time).
  preparing,

  /// Waiting for the reader to start reciting the current ayah.
  ready,

  /// The mic is on; each word appears as the reader says it right.
  listening,

  /// The try ended; the last of their audio is being recognised.
  checking,

  /// The ayah is done with: every word shows and its grade is final.
  ayahDone,

  /// Every ayah in the range has been recited.
  done,

  /// Something stopped the session; see [TasmeeController.error].
  error,
}

/// One Tasmee' (تسميع) session on the Mushaf: the reader recites a range
/// from memory, ayah by ayah, to the phone, with no reciter in between — the
/// AI is the teacher who listens.
///
/// It runs on the page itself, like Subac: the ayahs ahead are under the
/// curtain, the current one lifts word by word as it is said right, and the
/// page paints [marks] and [grades] — see [isRevealed] and [hiddenWordsOf].
/// Its controls are one card (`TasmeeCard`).
///
/// Each ayah follows [TasmeeAyah]'s rules: words appear in order as they
/// are said right; at a word that is not, nothing further appears until it
/// is said right — the mic stays open, the word is marked and the phone
/// vibrates (see [mistakes]), and the reader says it again — and the second
/// time it is missed it is given as a hint. The reader starts each ayah on
/// their tap, and may repeat one as often as they like.
///
/// Shares the reader screen's one [HifzEar] (the mic and the speech model)
/// with Subac and Macalin, so it never disposes it.
class TasmeeController extends ChangeNotifier {
  final HifzEar _ear;
  final HifzLessonSource _source;

  /// Pause in the reader's voice that ends a try, once they have spoken.
  static const Duration silenceToFinish = Duration(seconds: 3);

  /// How long a try waits for the reader to start.
  static const Duration noVoiceTimeout = Duration(seconds: 12);

  /// After a mistake, how long the reader may sit silent, thinking, before
  /// that counts as not remembering the word again (the second time, a
  /// hint). Only silence counts here: going on, or back to the start of
  /// the ayah, never does.
  static const Duration stuckTimeout = Duration(seconds: 8);

  /// After the last word is reached, how long to let its tail come through.
  static const Duration endGrace = Duration(milliseconds: 700);

  TasmeeController({required HifzEar ear, required HifzLessonSource source})
    : _ear = ear,
      _source = source;

  TasmeePhase _phase = TasmeePhase.idle;
  TasmeePhase get phase => _phase;

  HifzError? _error;
  HifzError? get error => _error;

  /// Speech model download progress (0..1) while it downloads the first
  /// time; null otherwise.
  double? _modelProgress;
  double? get modelProgress => _modelProgress;

  List<TasmeeAyah> _recalls = [];
  Map<(int, int), int> _indexByAyah = const {};

  /// The session's ayahs, in order.
  List<TasmeeAyah> get recalls => List.unmodifiable(_recalls);

  int _index = 0;
  int get currentIndex => _index;
  TasmeeAyah? get current => _index < _recalls.length ? _recalls[_index] : null;

  /// How loud the mic hears the reader, 0..1.
  ValueListenable<double> get voiceLevel => _ear.level;

  /// Mistakes so far — a word not right, or not remembered. Goes up by one
  /// with each; the reader screen vibrates on it.
  int get mistakes => _mistakes;
  int _mistakes = 0;

  /// A session is on (running, finished, or stopped by an error).
  bool get isActive => _phase != TasmeePhase.idle;

  /// Whether the session has the microphone (or is opening it). Opening it
  /// takes audio focus, which the reader would otherwise take for a phone
  /// call — it checks this first.
  bool get ownsMic => _micOpen;

  bool isInRange(int surah, int ayah) =>
      isActive && _indexByAyah.containsKey((surah, ayah));

  /// Whether [surah]/[ayah]'s text reads normally: outside the range, the
  /// ayahs already recited, the current one once it is done, and every ayah
  /// at the end.
  bool isRevealed(int surah, int ayah) {
    final index = _indexByAyah[(surah, ayah)];
    if (!isActive || index == null) return true;
    if (_phase == TasmeePhase.done) return true;
    if (index < _index) return true;
    if (index > _index) return false;
    return _recalls[index].settled;
  }

  /// Word positions of the current ayah still hidden — the curtain lifts
  /// word by word as the reader says each right. Null for any other ayah
  /// (wholly hidden or shown — see [isRevealed]).
  Set<int>? hiddenWordsOf(int surah, int ayah) {
    final index = _indexByAyah[(surah, ayah)];
    if (!isActive || index == null || index != _index) return null;
    final recall = _recalls[index];
    if (recall.settled) return null;
    return {
      for (var i = 0; i < recall.words.length; i++)
        if (!recall.isShown(i)) recall.words[i].position,
    };
  }

  /// Every coloured word, keyed by `(surah, ayah, wordPosition)` — green
  /// once said right, or the yellow / red of a word still under its cover.
  Map<(int, int, int), HifzWordStatus> get marks => {
    if (isActive)
      for (final r in _recalls)
        for (var i = 0; i < r.words.length; i++)
          if (r.words[i].position > 0)
            (r.ayah.surah, r.ayah.ayah, r.words[i].position): ?r.markOf(i),
  };

  /// The ring round each ayah the session is done with.
  Map<(int, int), HifzAyahGrade> get grades => {
    if (isActive)
      for (final r in _recalls) (r.ayah.surah, r.ayah.ayah): ?r.ring,
  };

  /// How the ayahs done so far went: right first time, fixed on a later
  /// try, and needed a hint.
  ({int good, int fixed, int hinted}) get tally {
    var good = 0, fixed = 0, hinted = 0;
    for (final r in _recalls) {
      switch (r.grade) {
        case SubacRecallGrade.good:
          good++;
        case SubacRecallGrade.fixed:
          fixed++;
        case SubacRecallGrade.hinted:
          hinted++;
        case null:
          break;
      }
    }
    return (good: good, fixed: fixed, hinted: hinted);
  }

  /// The ayahs not recited without a slip — what "Repeat weak ayahs" goes
  /// over.
  List<AyahPosition> get weakAyahs => [
    for (final r in _recalls)
      if (r.grade != null && r.grade != SubacRecallGrade.good) r.ayah,
  ];

  /// Bumped whenever the session moves on or stops, so a late callback (the
  /// recogniser, a timer) from an earlier try is ignored.
  int _epoch = 0;
  bool _disposed = false;
  bool _micOpen = false;
  Timer? _listenTimer;
  Timer? _endTimer;
  DateTime _tryStarted = DateTime(0);

  /// When the reader last had to start a word over; a pause is timed from
  /// this or their voice, whichever is later.
  DateTime _quietFrom = DateTime(0);
  List<HifzWordResult> _heard = const [];

  /// Starts opening the speech model ahead of the session, so Start rarely
  /// has to wait for it.
  void warmUp() => _ear.warmUp();

  /// Starts a session over [from]..[to] (or just [only], in order), replacing
  /// any session already on. The first ayah then waits for [listen].
  Future<void> start(
    AyahPosition from,
    AyahPosition to, {
    List<AyahPosition>? only,
  }) async {
    await _halt();
    final epoch = _epoch;
    _error = null;
    _index = 0;
    _modelProgress = null;
    _setPhase(TasmeePhase.preparing);

    final recalls = <TasmeeAyah>[];
    for (final pos in only ?? _source.between(from, to)) {
      final words = await _source.wordsOf(pos);
      if (words.isNotEmpty) recalls.add(TasmeeAyah(pos, words));
    }
    if (epoch != _epoch) return;
    _recalls = recalls;
    _indexByAyah = {
      for (var i = 0; i < recalls.length; i++)
        (recalls[i].ayah.surah, recalls[i].ayah.ayah): i,
    };
    if (_recalls.isEmpty) return _fail(HifzError.modelFailed);

    if (!await _ear.requestPermission()) return _fail(HifzError.micDenied);
    if (epoch != _epoch) return;
    try {
      await _ear.prepare(
        onDownload: (p) {
          if (epoch != _epoch) return;
          _modelProgress = p;
          _notify();
        },
        onLoading: () {
          if (epoch != _epoch) return;
          _modelProgress = null;
          _notify();
        },
      );
    } on HifzEarException catch (e) {
      if (epoch == _epoch) _fail(_errorOf(e.error));
      return;
    }
    if (epoch != _epoch) return;
    _modelProgress = null;
    _setPhase(TasmeePhase.ready);
  }

  /// Another session over just the ayahs that were not right first time.
  Future<void> startWeak() async {
    final weak = weakAyahs;
    if (weak.isEmpty) return;
    await start(weak.first, weak.last, only: weak);
  }

  /// Opens the mic on the current ayah, from the first word not yet done —
  /// the reader's tap in [TasmeePhase.ready]. It stays open until the ayah
  /// is done: a mistake is marked on the page and counted ([mistakes]), and
  /// the reader just says the word again.
  Future<void> listen() async {
    if (_phase != TasmeePhase.ready) return;
    final ayah = current;
    if (ayah == null) return;
    final epoch = ++_epoch;
    _cancelTimers();
    ayah.beginTry();
    final words = ayah.listenWords;
    _heard = [for (final w in words) HifzWordResult(w, HifzWordStatus.pending)];
    _micOpen = true;
    _setPhase(TasmeePhase.listening);
    try {
      await _ear.start(words, (results) => _onHeard(epoch, results));
    } on HifzEarException catch (e) {
      _micOpen = false;
      if (epoch == _epoch) _fail(_errorOf(e.error));
      return;
    }
    if (epoch != _epoch) return;
    _tryStarted = _quietFrom = clock.now();
    _listenTimer = Timer.periodic(const Duration(milliseconds: 200), (_) {
      if (epoch == _epoch) _checkTryEnd();
    });
  }

  void _onHeard(int epoch, List<HifzWordResult> results) {
    if (epoch != _epoch || _phase != TasmeePhase.listening) return;
    final ayah = current!;
    _heard = results;
    final mistake = ayah.hear(results);
    _notify();
    if (mistake) return _miss(results);
    if (_endTimer == null && HifzLessonRules.reachedEnd(results)) {
      _endTimer = Timer(endGrace, () {
        if (epoch != _epoch) return;
        _endTimer = null;
        if (current!.allHeard) {
          unawaited(finishTry());
        } else {
          // The last word was not right: marked, and said again.
          _miss(_heard);
        }
      });
    }
  }

  /// A word not right — or not remembered: it is counted (the second time,
  /// given as a hint), and matching starts over from it with the mic still
  /// open. Done with the ayah if that was its last word.
  void _miss(List<HifzWordResult> results) {
    final ayah = current!;
    _endTimer?.cancel();
    _endTimer = null;
    ayah.endTry(results);
    _mistakes++;
    if (ayah.finished) {
      unawaited(_settle());
      return;
    }
    ayah.beginTry();
    final words = ayah.listenWords;
    _heard = [for (final w in words) HifzWordResult(w, HifzWordStatus.pending)];
    _quietFrom = clock.now();
    _ear.rematch(words);
    _notify();
  }

  /// Closes the mic on an ayah that is done.
  Future<void> _settle() async {
    final epoch = ++_epoch;
    _cancelTimers();
    if (_micOpen) {
      _micOpen = false;
      await _ear.cancel();
    }
    if (epoch != _epoch || _disposed) return;
    current!.settled = true;
    _setPhase(TasmeePhase.ayahDone);
  }

  /// A pause in the reader's voice: having spoken, they stopped at a word —
  /// not remembering it counts as a miss — or, with every word said, the
  /// ayah is done. After a mistake, silence alone counts only after
  /// [stuckTimeout]: they may be thinking. A try that never started (the
  /// reader has stepped away) is dropped, not counted: the session waits for
  /// their tap again.
  void _checkTryEnd() {
    if (_phase != TasmeePhase.listening || _endTimer != null) return;
    final now = clock.now();
    final lastVoice = _ear.lastVoice;
    if (lastVoice == null) {
      if (now.difference(_tryStarted) >= noVoiceTimeout) unawaited(_dropTry());
      return;
    }
    // Stopped at a word already missed once: they are thinking it over, so
    // only a long silence counts — saying it wrong again counts at once.
    final pause = current!.atMissedWord ? stuckTimeout : silenceToFinish;
    final quietFrom = lastVoice.isAfter(_quietFrom) ? lastVoice : _quietFrom;
    if (now.difference(quietFrom) < pause) return;
    if (current!.allHeard) {
      unawaited(finishTry());
    } else {
      _miss(_heard);
    }
  }

  Future<void> _dropTry() async {
    await _halt();
    current?.beginTry();
    _setPhase(TasmeePhase.ready);
  }

  /// Ends the try now — what Done does: the mic closes and the last of the
  /// reader's audio is recognised. The ayah is then done
  /// ([TasmeePhase.ayahDone]), or a word was not right and the reader taps
  /// the mic to go on from it ([TasmeePhase.ready]).
  Future<void> finishTry() async {
    if (_phase != TasmeePhase.listening) return;
    final ayah = current!;
    final epoch = _epoch;
    _cancelTimers();
    _setPhase(TasmeePhase.checking);
    final results = await _ear.finish();
    _micOpen = false;
    if (epoch != _epoch || _disposed) return;

    ayah.endTry(results.isEmpty ? _heard : results);
    if (ayah.finished) {
      ayah.settled = true;
      return _setPhase(TasmeePhase.ayahDone);
    }
    _mistakes++;
    _setPhase(TasmeePhase.ready);
  }

  /// Starts the current ayah over from a clean slate — as often as the
  /// reader likes, until it is right.
  Future<void> repeatAyah() async {
    final ayah = current;
    if (ayah == null || _phase != TasmeePhase.ayahDone) return;
    await _halt();
    _recalls[_index] = TasmeeAyah(ayah.ayah, ayah.words);
    _setPhase(TasmeePhase.ready);
  }

  /// On to the next ayah, or to the end of the session after the last.
  void next() {
    if (_phase != TasmeePhase.ayahDone) return;
    if (_index + 1 < _recalls.length) {
      _index++;
      _setPhase(TasmeePhase.ready);
    } else {
      _setPhase(TasmeePhase.done);
    }
  }

  /// Ends the session and clears its marks from the page.
  Future<void> stop() async {
    await _halt();
    _recalls = [];
    _indexByAyah = const {};
    _index = 0;
    _error = null;
    _setPhase(TasmeePhase.idle);
  }

  Future<void> _halt() async {
    _epoch++;
    _cancelTimers();
    if (_micOpen) {
      _micOpen = false;
      await _ear.cancel();
    }
  }

  void _cancelTimers() {
    _listenTimer?.cancel();
    _listenTimer = null;
    _endTimer?.cancel();
    _endTimer = null;
  }

  void _fail(HifzError error) {
    _cancelTimers();
    _error = error;
    _setPhase(TasmeePhase.error);
  }

  static HifzError _errorOf(HifzEarError e) => switch (e) {
    HifzEarError.modelNotConfigured => HifzError.modelNotConfigured,
    HifzEarError.downloadFailed => HifzError.downloadFailed,
    HifzEarError.modelFailed => HifzError.modelFailed,
    HifzEarError.micDenied => HifzError.micDenied,
    HifzEarError.micFailed => HifzError.micFailed,
  };

  void _setPhase(TasmeePhase phase) {
    _phase = phase;
    _notify();
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _epoch++;
    _cancelTimers();
    // The ear belongs to the reader screen; only this session's turn ends.
    if (_micOpen) unawaited(_ear.cancel());
    super.dispose();
  }
}
