import 'dart:async';

import 'package:clock/clock.dart';
import 'package:flutter/foundation.dart';

import '../../audio/data/audio_playback_service.dart';
import '../../audio/data/playback_state_repository.dart';
import '../../audio/domain/ayah_position.dart';
import '../../quran/domain/quran_metadata_repository.dart';
import '../domain/subac_phase.dart';
import '../domain/subac_setup.dart';

/// Drives one Subac (alternating recitation) session as a deterministic state
/// machine — `reciterPlaying → userReading → [userReview] → reciterPlaying → …
/// → completed` — over an explicit ayah range.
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
/// The two silent phases:
/// - [SubacPhase.userReading] (the user's turn to recite this ayah from
///   memory, still hidden) lasts as long as that ayah's own recitation would
///   — its audio length, read without playing it — divided by the current
///   playback speed, so speeding the session up shortens the recall window
///   the same way it shortens the reciter's turns.
/// - [SubacPhase.userReview] (the ayah revealed, a moment to check it) is a
///   fixed [_reviewDuration] and only happens when the session's
///   [SubacReviewMode] is [SubacReviewMode.reviewFiveSeconds]; with
///   [SubacReviewMode.skip] the next ayah begins the instant the user's turn
///   ends. Either way the ayah is revealed as the turn ends and stays so.
///
/// Owned by the reader screen (it is a reading activity, and ends when the
/// reader is closed), which provides it to its own subtree — see
/// `QuranReaderScreen`.
class SubacController extends ChangeNotifier {
  /// The one audio stack, shared with the reciter bar — Subac never builds a
  /// second player or timer of its own.
  final AudioPlaybackService playback;

  /// Where the current playback speed is read from, and the [Listenable] a
  /// mid-phase speed change arrives on.
  final PlaybackStateRepository playbackState;

  final QuranMetadataRepository quranMetadata;

  SubacController({
    required this.playback,
    required this.playbackState,
    required this.quranMetadata,
  }) {
    _lastSpeed = playbackState.value.speed;
    playbackState.addListener(_onPlaybackStatusChanged);
  }

  /// The fixed window the ayah stays revealed after the user's turn so they
  /// can check what they recited, when the session's [SubacReviewMode] asks
  /// for it. Like [_userReadingDuration], a reading pace — never speed-scaled.
  static const Duration _reviewDuration = Duration(seconds: 5);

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

  bool get isActive => _session != null;

  /// True while the range's audio is downloading ahead of [start].
  bool get isPreparing => _preparing;
  bool _preparing = false;

  set isPreparing(bool value) {
    if (_disposed || _preparing == value) return;
    _preparing = value;
    notifyListeners();
  }

  SubacPhase? get phase => _session?.phase;

  bool get isPaused => _session?.isPaused ?? false;

  /// The ayah currently in play — the reciter's during
  /// [SubacPhase.reciterPlaying], the user's during [SubacPhase.userReading]
  /// and [SubacPhase.userReview]. Null when no session is running.
  AyahPosition? get currentAyah => _session?.current;

  /// Whether it is the reciter's turn on the current ayah (as opposed to the
  /// user's). Meaningless without an active session.
  bool get isReciterTurn =>
      _session != null && _session!.isReciterTurn(_session!.index);

  /// 1-based position of the current ayah within the session's range.
  int get position => (_session?.index ?? 0) + 1;

  /// How many ayahs the running session covers.
  int get total => _session?.ayahs.length ?? 0;

  /// Full length of the current silent turn (your turn or review), or null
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
  bool isInRange(int surah, int ayah) =>
      _session?.indexByAyah.containsKey((surah, ayah)) ?? false;

  /// Whether [surah]/[ayah]'s text should be shown. Anything outside a
  /// running session or its range reads normally, so this is true there;
  /// inside the range it is true only once that ayah's turn has begun — a
  /// completed ayah never goes back to hidden.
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
    if (isActive) return;
    final ayahs = _expandRange(setup.start, setup.end);
    if (ayahs.isEmpty) return;
    _session = _SubacSession(
      ayahs: ayahs,
      reciterStarts: setup.reciterStarts,
      reviewMode: setup.reviewMode,
    );
    _lastKnownAyahLength = _fallbackAyahLength;
    _lastSpeed = playbackState.value.speed;
    playbackState.enableFollowPage();
    notifyListeners();
    await _enterAyah(0);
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
    } else if (session.onTimerDone != null) {
      _armTimer(session, session.pausedRemaining, session.onTimerDone!);
    }
    notifyListeners();
  }

  Future<void> togglePauseResume() => isPaused ? resume() : pause();

  /// Ends the session, whatever phase it is on, and stops any audio. The
  /// page returns to reading normally — every ayah visible again.
  Future<void> stop() async {
    if (_session == null) return;
    _epoch++;
    _cancelTimer(_session);
    _session = null;
    await playback.stop();
    notifyListeners();
  }

  bool _disposed = false;

  @override
  void dispose() {
    _disposed = true;
    _epoch++;
    _cancelTimer(_session);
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

  /// The user's turn on [index] is over. Their ayah is revealed now and stays
  /// so for the rest of the session. Then, depending on the session's
  /// [SubacReviewMode], either hold on [SubacPhase.userReview] for a fixed
  /// five-second check or continue to the next ayah at once.
  void _endUserTurn(int index) {
    final session = _session;
    if (session == null || session.index != index) return;
    session.revealedThrough = index;

    if (session.isLast) {
      _complete();
      return;
    }

    if (session.reviewMode == SubacReviewMode.reviewFiveSeconds) {
      session.phase = SubacPhase.userReview;
      notifyListeners();
      _startTimer(
        session,
        _reviewDuration,
        () => unawaited(_enterAyah(index + 1)),
      );
      return;
    }

    // Skip review — straight on, the ayah simply left revealed behind us.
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
  /// does for the reciter's own audio. [SubacPhase.userReview] is a fixed
  /// window and is deliberately left untouched.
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
  final SubacReviewMode reviewMode;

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
    required this.reviewMode,
  }) : indexByAyah = {
         for (var i = 0; i < ayahs.length; i++)
           (ayahs[i].surah, ayahs[i].ayah): i,
       };

  bool isReciterTurn(int i) => reciterStarts ? i.isEven : i.isOdd;

  AyahPosition get current => ayahs[index];

  bool get isLast => index >= ayahs.length - 1;
}
