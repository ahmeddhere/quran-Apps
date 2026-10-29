import 'dart:async';

import 'package:clock/clock.dart';
import 'package:flutter/foundation.dart';

import '../../audio/data/audio_playback_service.dart';
import '../../audio/data/playback_state_repository.dart';
import '../../audio/domain/ayah_position.dart';
import '../../hifz/data/hifz_block_repository.dart';
import '../../hifz/data/hifz_ear.dart';
import '../../hifz/domain/hifz_lesson.dart';
import '../../hifz/domain/hifz_word.dart';
import '../../quran/domain/quran_metadata_repository.dart';
import '../domain/subac_phase.dart';
import '../domain/subac_recall.dart';
import '../domain/subac_setup.dart';
import '../domain/subac_view.dart';

/// Drives one Subac (alternating recitation) session as a deterministic state
/// machine — `reciterPlaying → userReading → reciterPlaying → … → completed`
/// — over an explicit ayah range.
///
/// Reuses the app's one audio stack rather than building a second: the
/// reciter's turns play through [AudioPlaybackService.playOneAyah] (one ayah,
/// a clear end, no queue advance).
///
/// The reciter recites an ayah once; the very next ayah is then the user's to
/// recall from memory, and the turns alternate straight through — the reciter
/// always picking up with the ayah immediately after the one the user just
/// recalled, never re-reciting anything.
///
/// The silent phase, [SubacPhase.userReading] (the user's turn to recite
/// this ayah from memory, still hidden), lasts as long as that ayah's own
/// recitation would — its audio length, read without playing it — divided by
/// the current playback speed, so speeding the session up shortens the recall
/// window the same way it shortens the reciter's turns. The next ayah begins
/// the instant the user's turn ends; their ayah is revealed then and stays so.
///
/// With the speech model and the mic at hand,
/// the reader's turn is listened to instead of timed: when the reciter stops
/// the turn waits for the reader to tap the mic ([startListening]), each
/// word appears as the reader says it right, and the turn ends on a pause in
/// their voice or the ✓ — see [SubacRecall] for the
/// tries and hints. The page shows it through [marks], [grades] and
/// [hiddenWordsOf].
///
/// Owned by the reader screen (it is a reading activity, and ends when the
/// reader is closed), which provides it to its own subtree — see
/// `QuranReaderScreen`.
class SubacController extends ChangeNotifier implements SubacView {
  /// The one audio stack, shared with the reciter bar — Subac never builds a
  /// second player or timer of its own.
  final AudioPlaybackService playback;

  /// Where the current playback speed is read from, and the [Listenable] a
  /// mid-phase speed change arrives on.
  final PlaybackStateRepository playbackState;

  final QuranMetadataRepository quranMetadata;

  /// What listens on the reader's turns; shared with Macalin and owned by
  /// the reader screen, which disposes it. Null: turns are always timed.
  final HifzEar? _ear;

  /// The words of an ayah, numbered as the page's word boxes are.
  final HifzLessonSource? _words;

  /// Pause in the reader's voice that ends a listened turn, once they have
  /// spoken.
  static const Duration silenceToFinish = Duration(seconds: 3);

  /// How long a listened turn waits for the reader to start.
  static const Duration noVoiceTimeout = Duration(seconds: 12);

  /// After the last word is reached, how long to let its tail come through.
  static const Duration endGrace = Duration(milliseconds: 700);

  /// The beat between one try and the next, showing what is left to fix —
  /// short, so the reader is not already speaking before the mic is open.
  static const Duration betweenTries = Duration(milliseconds: 600);

  SubacController({
    required this.playback,
    required this.playbackState,
    required this.quranMetadata,
    HifzEar? ear,
    HifzLessonSource? words,
  }) : _ear = ear,
       _words = words {
    _lastSpeed = playbackState.value.speed;
    playbackState.addListener(_onPlaybackStatusChanged);
  }

  /// Stand-in length used before any real one has been measured, and whenever
  /// an ayah's own length can't be read (its audio isn't downloaded). Every
  /// following ayah re-measures, so a wrong guess here is one slightly-off
  /// phase, never a stuck one.
  static const Duration _fallbackAyahLength = Duration(seconds: 6);

  _SubacSession? _session;
  double _lastSpeed = 1;
  Duration _lastKnownAyahLength = _fallbackAyahLength;

  /// Bumped by [stop] and [dispose] so a late async callback (a probe, or a
  /// clip that finishes just after the reader ends the session) belonging to
  /// a session that is already over is recognised and dropped.
  int _epoch = 0;

  @override
  bool get isActive => _session != null;

  /// True while the range's audio is downloading ahead of [start], or the
  /// speech model is being made ready.
  bool get isPreparing => _preparing || _preparingModel;
  bool _preparing = false;
  bool _preparingModel = false;

  /// Speech model download progress (0..1) while it downloads the first
  /// time; null otherwise.
  double? get modelProgress => _modelProgress;
  double? _modelProgress;

  /// Whether this session listens on the reader's turns.
  @override
  bool get aiActive => _session?.ai ?? false;

  /// The mic is open on the reader's turn.
  bool get isListening => _session?.listening ?? false;

  /// A try just ended with words to fix; the next opens in a moment.
  bool get isBetweenTries => _session?.betweenTries ?? false;

  /// The reader's listened turn is waiting for them to tap the mic.
  bool get awaitingTap => _session?.awaitingTap ?? false;

  /// Opens the mic on the reader's turn — the mic button they tap when
  /// they are ready to recite.
  Future<void> startListening() async {
    final session = _session;
    if (session == null || !session.awaitingTap || session.isPaused) return;
    session.awaitingTap = false;
    await _listen(session.index);
  }

  /// The current listened ayah's try, 1-based.
  int get recallTry {
    final session = _session;
    if (session == null) return 1;
    return (session.recalls[session.index]?.tries ?? 0) + 1;
  }

  /// How loud the mic hears the reader, 0..1.
  ValueListenable<double>? get voiceLevel => _ear?.level;

  bool _micOpen = false;

  /// Whether the session has the microphone. Opening it takes audio focus,
  /// which the reader would otherwise take for a phone call and pause over.
  bool get ownsMic => _micOpen;

  /// Every coloured word of a listened session, keyed by
  /// `(surah, ayah, wordPosition)` — green shown, or the yellow / red cover
  /// of a word still hidden.
  @override
  Map<(int, int, int), HifzWordStatus> get marks {
    final session = _session;
    if (session == null) return const {};
    return {
      for (final r in session.recalls.values)
        for (var i = 0; i < r.words.length; i++)
          (r.ayah.surah, r.ayah.ayah, r.words[i].position): ?r.markOf(i),
    };
  }

  /// The ring round each listened ayah the session is done with.
  @override
  Map<(int, int), HifzAyahGrade> get grades {
    final session = _session;
    if (session == null) return const {};
    return {
      for (final r in session.recalls.values)
        (r.ayah.surah, r.ayah.ayah): ?r.ring,
    };
  }

  /// Word positions of [surah]/[ayah] still hidden while the reader recites
  /// it — the curtain lifts word by word. Null when the ayah is not being
  /// listened to word by word (it is wholly hidden or shown — see
  /// [isRevealed]).
  @override
  Set<int>? hiddenWordsOf(int surah, int ayah) {
    final session = _session;
    if (session == null || !session.ai) return null;
    final index = session.indexByAyah[(surah, ayah)];
    if (index == null || index != session.index) return null;
    final recall = session.recalls[index];
    if (recall == null || recall.settled) return null;
    return {
      for (var i = 0; i < recall.words.length; i++)
        if (!recall.isShown(i)) recall.words[i].position,
    };
  }

  /// Listened ayahs the session is done with.
  int get recalledCount =>
      _session?.recalls.values.where((r) => r.settled).length ?? 0;

  /// Of [recalledCount], those said without a hint.
  int get recalledWell =>
      _session?.recalls.values
          .where((r) => r.settled && r.grade != SubacRecallGrade.hinted)
          .length ??
      0;

  int _gradeCount(SubacRecallGrade grade) =>
      _session?.recalls.values
          .where((r) => r.settled && r.grade == grade)
          .length ??
      0;

  /// Listened ayahs right on the first try.
  int get recalledGood => _gradeCount(SubacRecallGrade.good);

  /// Listened ayahs fixed on the second try, no hint.
  int get recalledFixed => _gradeCount(SubacRecallGrade.fixed);

  /// Listened ayahs that needed a hint.
  int get recalledHinted => _gradeCount(SubacRecallGrade.hinted);

  /// Listened ayahs that needed a hint — what ↻ goes over again.
  List<AyahPosition> get weakAyahs => [
    for (final r in _session?.recalls.values ?? const <SubacRecall>[])
      if (r.settled && r.grade == SubacRecallGrade.hinted) r.ayah,
  ];

  set isPreparing(bool value) {
    if (_disposed || _preparing == value) return;
    _preparing = value;
    notifyListeners();
  }

  SubacPhase? get phase => _session?.phase;

  bool get isPaused => _session?.isPaused ?? false;

  /// The ayah currently in play — the reciter's during
  /// [SubacPhase.reciterPlaying], the user's during [SubacPhase.userReading].
  /// Null when no session is running.
  @override
  AyahPosition? get currentAyah => _session?.current;

  /// Whether it is the reciter's turn on the current ayah (as opposed to the
  /// user's). Meaningless without an active session.
  bool get isReciterTurn =>
      _session != null && _session!.isReciterTurn(_session!.index);

  /// 1-based position of the current ayah within the session's range.
  int get position => (_session?.index ?? 0) + 1;

  /// How many ayahs the running session covers.
  int get total => _session?.ayahs.length ?? 0;

  /// Full length of the current silent turn (the user's turn), or null
  /// while the reciter is playing or the turn's length is still being read.
  Duration? get turnLength {
    final session = _session;
    if (session == null || session.onTimerDone == null) return null;
    return session.turnLength;
  }

  /// Time left in the current silent turn, or null outside one.
  Duration? get turnRemaining {
    final session = _session;
    if (session == null || session.onTimerDone == null) return null;
    if (session.isPaused || session.timerStartedAt == null) {
      return session.pausedRemaining;
    }
    final left =
        session.timerTotal - clock.now().difference(session.timerStartedAt!);
    return left < Duration.zero ? Duration.zero : left;
  }

  /// Whether [surah]/[ayah] falls inside the running session's range.
  @override
  bool isInRange(int surah, int ayah) =>
      _session?.indexByAyah.containsKey((surah, ayah)) ?? false;

  /// Whether [surah]/[ayah]'s text should be shown. Anything outside a
  /// running session or its range reads normally, so this is true there;
  /// inside the range it is true only once that ayah's turn has begun — a
  /// completed ayah never goes back to hidden.
  @override
  bool isRevealed(int surah, int ayah) {
    final session = _session;
    if (session == null) return true;
    final index = session.indexByAyah[(surah, ayah)];
    if (index == null) return true;
    return index <= session.revealedThrough;
  }

  /// Begins a session over [setup]'s range. A no-op if one is already
  /// running. Assumes the range's audio has been downloaded (the setup sheet
  /// does that, showing progress) but tolerates individual files being
  /// missing — a reciter ayah with no audio is simply skipped past.
  Future<void> start(SubacSetup setup) async {
    if (isActive || _preparingModel) return;
    final ayahs = _expandRange(setup.start, setup.end);
    if (ayahs.isEmpty) return;
    await _begin(
      ayahs,
      reciterStarts: setup.reciterStarts,
      // Every session listens; [_readyEar] falls back to timed turns when
      // the mic or the speech model cannot be had.
      ai: true,
    );
  }

  /// A new session over just the [weakAyahs]: the reciter recites the ayah
  /// before each, then the reader recites the weak one.
  Future<void> startWeak() async {
    final session = _session;
    if (session == null) return;
    final weak = weakAyahs;
    if (weak.isEmpty) return;
    final ayahs = <AyahPosition>[];
    final users = <int>{};
    for (final w in weak) {
      if (w.ayah > 1) {
        final before = AyahPosition(w.surah, w.ayah - 1);
        if (ayahs.isEmpty || ayahs.last != before) ayahs.add(before);
      }
      users.add(ayahs.length);
      ayahs.add(w);
    }
    final ai = session.ai;
    await stop();
    await _begin(ayahs, reciterStarts: true, ai: ai, userIndexes: users);
  }

  Future<void> _begin(
    List<AyahPosition> ayahs, {
    required bool reciterStarts,
    required bool ai,
    Set<int>? userIndexes,
  }) async {
    final epoch = _epoch;
    final listening = ai && await _readyEar();
    if (_epoch != epoch || _disposed || isActive) return;
    _session = _SubacSession(
      ayahs: ayahs,
      reciterStarts: reciterStarts,
      ai: listening,
      userIndexes: userIndexes,
    );
    _lastKnownAyahLength = _fallbackAyahLength;
    _lastSpeed = playbackState.value.speed;
    playbackState.enableFollowPage();
    notifyListeners();
    await _enterAyah(0);
  }

  /// Asks for the mic and makes the speech model ready (downloading it the
  /// first time). False — the session's turns are then timed — when either
  /// is not to be had.
  Future<bool> _readyEar() async {
    final ear = _ear;
    if (ear == null || _words == null) return false;
    final epoch = _epoch;
    _preparingModel = true;
    _modelProgress = null;
    notifyListeners();
    try {
      if (!await ear.requestPermission()) return false;
      if (_epoch != epoch) return false;
      await ear.prepare(
        onDownload: (p) {
          if (_epoch != epoch || _disposed) return;
          _modelProgress = p;
          notifyListeners();
        },
        onLoading: () {
          if (_epoch != epoch || _disposed) return;
          _modelProgress = null;
          notifyListeners();
        },
      );
      return _epoch == epoch;
    } catch (e) {
      // Any failure — no permission, no model, or a recorder plugin that is
      // not there at all — means timed turns, never a session that cannot
      // start.
      debugPrint('Subac: listening unavailable ($e); turns are timed');
      return false;
    } finally {
      _preparingModel = false;
      _modelProgress = null;
      if (!_disposed) notifyListeners();
    }
  }

  /// Pauses the session within whatever phase it is on — the reciter's audio,
  /// or the countdown of a silent phase — so it resumes exactly where it
  /// left off.
  Future<void> pause() async {
    final session = _session;
    if (session == null ||
        session.isPaused ||
        session.phase == SubacPhase.completed) {
      return;
    }
    session.isPaused = true;
    if (session.phase == SubacPhase.reciterPlaying) {
      await playback.pause();
    } else if (session.ai && session.phase == SubacPhase.userReading) {
      // A listened turn cannot hold mid-sentence: the try is dropped, and
      // on resume the reader taps the mic to start it over.
      await _dropTry(session);
      session.awaitingTap = true;
    } else if (session.timer != null) {
      final elapsed = clock.now().difference(session.timerStartedAt!);
      var remaining = session.timerTotal - elapsed;
      if (remaining < Duration.zero) remaining = Duration.zero;
      session.pausedRemaining = remaining;
      session.timer!.cancel();
      session.timer = null;
    }
    notifyListeners();
  }

  Future<void> resume() async {
    final session = _session;
    if (session == null || !session.isPaused) return;
    session.isPaused = false;
    if (session.phase == SubacPhase.reciterPlaying) {
      await playback.resume();
    } else if (session.ai && session.phase == SubacPhase.userReading) {
      // Waits for the reader's tap on the mic (see [startListening]).
    } else if (session.onTimerDone != null) {
      _armTimer(session, session.pausedRemaining, session.onTimerDone!);
    }
    notifyListeners();
  }

  Future<void> togglePauseResume() => isPaused ? resume() : pause();

  /// Ends the session, whatever phase it is on, and stops any audio. The
  /// page returns to reading normally — every ayah visible again.
  Future<void> stop() async {
    if (_preparingModel) {
      // Still getting the model ready: the start that is waiting on it ends.
      _epoch++;
      _preparingModel = false;
      _modelProgress = null;
      notifyListeners();
    }
    if (_session == null) return;
    _epoch++;
    _turnEpoch++;
    _cancelTimer(_session);
    _cancelListen(_session);
    _session = null;
    if (_micOpen) {
      _micOpen = false;
      await _ear?.cancel();
    }
    await playback.stop();
    notifyListeners();
  }

  bool _disposed = false;

  @override
  void dispose() {
    _disposed = true;
    _epoch++;
    _turnEpoch++;
    _cancelTimer(_session);
    _cancelListen(_session);
    if (_micOpen) unawaited(_ear?.cancel());
    playbackState.removeListener(_onPlaybackStatusChanged);
    final wasActive = _session != null;
    _session = null;
    if (wasActive) unawaited(playback.stop());
    super.dispose();
  }

  // ---- the state machine ------------------------------------------------

  Future<void> _enterAyah(int index) async {
    final session = _session;
    if (session == null) return;
    final epoch = _epoch;
    session.index = index;
    _cancelTimer(session);

    if (session.isReciterTurn(index)) {
      session.phase = SubacPhase.reciterPlaying;
      session.revealedThrough = index;
      notifyListeners();
      final pos = session.ayahs[index];
      await playback.playOneAyah(
        pos.surah,
        pos.ayah,
        onEnded: (playedDuration) {
          if (_epoch != epoch) return;
          _onReciterAyahEnded(index, playedDuration);
        },
      );
      if (_epoch != epoch) return;
      if (playback.isCurrentAudioMissing) {
        // No file for this ayah — nothing to hear or wait on. Move straight
        // on to the user's turn.
        _onReciterAyahEnded(index, Duration.zero);
      }
    } else {
      await _beginUserReading(index);
    }
  }

  void _onReciterAyahEnded(int index, Duration playedDuration) {
    final session = _session;
    if (session == null ||
        session.index != index ||
        session.phase != SubacPhase.reciterPlaying) {
      return;
    }
    if (playedDuration > Duration.zero) _lastKnownAyahLength = playedDuration;

    if (session.isLast) {
      _complete();
      return;
    }

    // The reciter's ayah is done — recited once. Straight on to the next
    // ayah, which is the user's to recall (still hidden). No pause between.
    unawaited(_beginUserReading(index + 1));
  }

  Future<void> _beginUserReading(int index) async {
    final session = _session;
    if (session == null) return;
    if (session.ai) return _awaitTap(index);
    final epoch = _epoch;
    _cancelTimer(session);
    session.index = index;
    session.phase = SubacPhase.userReading;
    // The ayah stays hidden — the user recites it from memory. It is revealed
    // only once the turn ends, in [_endUserTurn].
    notifyListeners();

    // The recall window is this ayah's own recited length — how long it would
    // take to hear it — read from the downloaded file without playing it, then
    // divided by the current playback speed so a sped-up session shortens the
    // recall the same way it shortens the reciter's turns. Falls back to the
    // last length measured, then a fixed guess, if the file's length can't be
    // read.
    final pos = session.ayahs[index];
    final probed = await playback.probeDuration(pos.surah, pos.ayah);
    if (_epoch != epoch || _session != session || session.index != index) {
      return;
    }
    final recall = (probed != null && probed > Duration.zero)
        ? probed
        : _lastKnownAyahLength;

    _startTimer(session, _scaled(recall), () => _endUserTurn(index));
  }

  // ---- listened turns --------------------------------------------------

  /// Bumped whenever a listened try ends, is dropped, or the session stops,
  /// so the mic's late callbacks and timers from it are ignored.
  int _turnEpoch = 0;

  /// The reader's listened turn at [index]: the ayah stays hidden and the
  /// mic stays closed until they tap it ([startListening]).
  void _awaitTap(int index) {
    final session = _session;
    if (session == null) return;
    _turnEpoch++;
    _cancelTimer(session);
    _cancelListen(session);
    session.index = index;
    session.phase = SubacPhase.userReading;
    session.betweenTries = false;
    session.awaitingTap = true;
    notifyListeners();
  }

  /// Opens the mic for a try at [index], the reader's ayah.
  Future<void> _listen(int index) async {
    final session = _session;
    if (session == null) return;
    final turn = ++_turnEpoch;
    _cancelTimer(session);
    _cancelListen(session);
    session.index = index;
    session.phase = SubacPhase.userReading;
    session.betweenTries = false;
    final pos = session.ayahs[index];
    var recall = session.recalls[index];
    if (recall == null) {
      final words = await _words!.wordsOf(pos);
      if (turn != _turnEpoch || _session != session) return;
      if (words.isEmpty) {
        // Nothing to listen for: this ayah's turn is timed.
        return _timedTurn(index);
      }
      recall = session.recalls[index] = SubacRecall(pos, words);
    }
    recall.beginTry();
    notifyListeners();
    if (session.isPaused) {
      // Paused while the words loaded: the reader taps the mic on resume.
      session.awaitingTap = true;
      notifyListeners();
      return;
    }

    _micOpen = true;
    session.listening = true;
    notifyListeners();
    try {
      await _ear!.start(recall.words, (results) {
        if (turn != _turnEpoch) return;
        recall!.hear(results);
        notifyListeners();
        if (session.endTimer == null && HifzLessonRules.reachedEnd(results)) {
          session.endTimer = Timer(endGrace, () {
            if (turn == _turnEpoch) unawaited(finishTurn());
          });
        }
      });
    } catch (e) {
      // As in [_readyEar]: whatever stops the mic, the turn is timed instead.
      debugPrint('Subac: mic failed ($e); turns are timed from here');
      _micOpen = false;
      session.listening = false;
      if (turn != _turnEpoch || _session != session) return;
      session.ai = false;
      return _timedTurn(index);
    }
    if (turn != _turnEpoch || _session != session) return;
    session.turnStartedAt = clock.now();
    session.listenTimer = Timer.periodic(const Duration(milliseconds: 200), (
      _,
    ) {
      if (turn == _turnEpoch) _checkListenEnd();
    });
  }

  /// A turn on [index] as it was before listening: a silent timer.
  Future<void> _timedTurn(int index) async {
    final session = _session;
    if (session == null) return;
    final ai = session.ai;
    session.ai = false;
    try {
      await _beginUserReading(index);
    } finally {
      session.ai = ai;
    }
  }

  /// Ends a listened try on a pause in the reader's voice, or when they never
  /// started.
  void _checkListenEnd() {
    final session = _session;
    if (session == null || !session.listening || session.endTimer != null) {
      return;
    }
    final now = clock.now();
    final lastVoice = _ear!.lastVoice;
    final started = session.turnStartedAt ?? now;
    if ((lastVoice != null && now.difference(lastVoice) >= silenceToFinish) ||
        (lastVoice == null && now.difference(started) >= noVoiceTimeout)) {
      unawaited(finishTurn());
    }
  }

  /// Ends the reader's try now — what the ✓ does. Either another try follows
  /// (words left to fix, or a hint to say) or the ayah is done.
  Future<void> finishTurn() async {
    final session = _session;
    if (session == null || !session.listening) return;
    final index = session.index;
    final recall = session.recalls[index]!;
    final turn = _turnEpoch;
    _cancelListen(session);
    session.listening = false;
    notifyListeners();
    final results = await _ear!.finish();
    _micOpen = false;
    if (turn != _turnEpoch || _session != session) return;

    final again = recall.endTry(
      results.isEmpty
          ? [
              for (final w in recall.words)
                HifzWordResult(w, HifzWordStatus.pending),
            ]
          : results,
    );
    if (again) {
      session.betweenTries = true;
      notifyListeners();
      session.listenTimer = Timer(betweenTries, () {
        if (turn == _turnEpoch && !session.isPaused) unawaited(_listen(index));
      });
      return;
    }
    _turnEpoch++;
    recall.settled = true;
    _endUserTurn(index);
  }

  /// Drops the try in progress (a pause): the mic closes and what it heard
  /// is forgotten.
  Future<void> _dropTry(_SubacSession session) async {
    _turnEpoch++;
    _cancelListen(session);
    session.listening = false;
    session.betweenTries = false;
    session.recalls[session.index]?.beginTry();
    if (_micOpen) {
      _micOpen = false;
      await _ear?.cancel();
    }
  }

  void _cancelListen(_SubacSession? session) {
    if (session == null) return;
    session.listenTimer?.cancel();
    session.listenTimer = null;
    session.endTimer?.cancel();
    session.endTimer = null;
  }

  /// The user's turn on [index] is over. Their ayah is revealed now and stays
  /// so for the rest of the session, and the next ayah begins at once.
  void _endUserTurn(int index) {
    final session = _session;
    if (session == null || session.index != index) return;
    session.revealedThrough = index;

    if (session.isLast) {
      _complete();
      return;
    }

    // Straight on, the ayah simply left revealed behind us.
    notifyListeners();
    unawaited(_enterAyah(index + 1));
  }

  void _complete() {
    final session = _session;
    if (session == null) return;
    _cancelTimer(session);
    session.phase = SubacPhase.completed;
    session.revealedThrough = session.ayahs.length - 1;
    notifyListeners();
  }

  // ---- timing ----------------------------------------------------------

  Duration _scaled(Duration duration) {
    final speed = playbackState.value.speed;
    if (speed <= 0) return duration;
    return Duration(microseconds: (duration.inMicroseconds / speed).round());
  }

  /// Records [onDone] as the current timed phase and starts its countdown —
  /// unless the session is paused, in which case [resume] starts it later.
  void _startTimer(
    _SubacSession session,
    Duration duration,
    VoidCallback onDone,
  ) {
    session.onTimerDone = onDone;
    session.turnLength = duration;
    if (session.isPaused) {
      session.pausedRemaining = duration;
      session.timer = null;
      session.timerTotal = duration;
      session.timerStartedAt = null;
      return;
    }
    _armTimer(session, duration, onDone);
  }

  void _armTimer(
    _SubacSession session,
    Duration duration,
    VoidCallback onDone,
  ) {
    session.timer?.cancel();
    var remaining = duration;
    if (remaining < Duration.zero) remaining = Duration.zero;
    session.timerTotal = remaining;
    session.timerStartedAt = clock.now();
    session.timer = Timer(remaining, () {
      session.timer = null;
      onDone();
    });
  }

  void _cancelTimer(_SubacSession? session) {
    session?.timer?.cancel();
    if (session != null) {
      session.timer = null;
      session.onTimerDone = null;
    }
  }

  /// Rescales the part of a running [SubacPhase.userReading] recall window
  /// still to come whenever the reader changes playback speed mid-turn, so the
  /// change lands immediately and proportionally — the same way it already
  /// does for the reciter's own audio.
  void _onPlaybackStatusChanged() {
    final speed = playbackState.value.speed;
    if (speed == _lastSpeed) return;
    final previousSpeed = _lastSpeed;
    _lastSpeed = speed;

    final session = _session;
    if (session == null ||
        session.isPaused ||
        session.phase != SubacPhase.userReading ||
        session.timer == null ||
        session.timerStartedAt == null ||
        session.onTimerDone == null) {
      return;
    }
    final elapsed = clock.now().difference(session.timerStartedAt!);
    final remainingAtOldSpeed = session.timerTotal - elapsed;
    if (remainingAtOldSpeed <= Duration.zero) return;
    final rescaled = Duration(
      microseconds: (remainingAtOldSpeed.inMicroseconds * previousSpeed / speed)
          .round(),
    );
    _armTimer(session, rescaled, session.onTimerDone!);
  }

  // ---- range -----------------------------------------------------------

  List<AyahPosition> _expandRange(AyahPosition start, AyahPosition end) {
    final surahs = quranMetadata.getSurahs();
    if (surahs.isEmpty) return const [];
    final startsBeforeEnd =
        start.surah < end.surah ||
        (start.surah == end.surah && start.ayah <= end.ayah);
    if (!startsBeforeEnd) return const [];

    final result = <AyahPosition>[];
    var inRange = false;
    for (final surah in surahs) {
      if (surah.number == start.surah) inRange = true;
      if (!inRange) continue;
      final firstAyah = surah.number == start.surah ? start.ayah : 1;
      final lastAyah = surah.number == end.surah ? end.ayah : surah.ayahCount;
      for (var ayah = firstAyah; ayah <= lastAyah; ayah++) {
        result.add(AyahPosition(surah.number, ayah));
      }
      if (surah.number == end.surah) break;
    }
    return result;
  }
}

/// One running session's mutable state — held apart from [SubacController] so
/// "is there a session" is a single null check and everything a session
/// carries is cleared together.
class _SubacSession {
  final List<AyahPosition> ayahs;
  final Map<(int, int), int> indexByAyah;
  final bool reciterStarts;

  /// The reader's ayahs, when they are not every other one (a session over
  /// the weak ayahs only).
  final Set<int>? userIndexes;

  /// Whether the reader's turns are listened to (see
  /// [SubacController.aiActive]).
  bool ai;

  /// The reader's listened ayahs, by index.
  final Map<int, SubacRecall> recalls = {};

  bool listening = false;
  bool betweenTries = false;
  bool awaitingTap = false;
  DateTime? turnStartedAt;
  Timer? listenTimer;
  Timer? endTimer;

  int index = 0;
  SubacPhase phase = SubacPhase.reciterPlaying;

  /// Highest ayah index whose text has been revealed. -1 before the first
  /// turn begins; every ayah at or below it stays shown for good.
  int revealedThrough = -1;

  bool isPaused = false;

  Timer? timer;
  Duration timerTotal = Duration.zero;
  DateTime? timerStartedAt;
  VoidCallback? onTimerDone;
  Duration pausedRemaining = Duration.zero;
  Duration turnLength = Duration.zero;

  _SubacSession({
    required this.ayahs,
    required this.reciterStarts,
    this.ai = false,
    this.userIndexes,
  }) : indexByAyah = {
         for (var i = 0; i < ayahs.length; i++)
           (ayahs[i].surah, ayahs[i].ayah): i,
       };

  bool isReciterTurn(int i) {
    final users = userIndexes;
    if (users != null) return !users.contains(i);
    return reciterStarts ? i.isEven : i.isOdd;
  }

  AyahPosition get current => ayahs[index];

  bool get isLast => index >= ayahs.length - 1;
}
