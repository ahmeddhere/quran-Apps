import 'dart:async';

import 'package:clock/clock.dart';
import 'package:flutter/foundation.dart';

import '../../audio/data/audio_queue.dart';
import '../../audio/domain/ayah_position.dart';
import '../domain/hifz_lesson.dart';
import '../domain/hifz_word.dart';
import 'hifz_block_repository.dart';
import 'hifz_ear.dart';
import 'hifz_teacher.dart';

/// A lesson's range and repeats — chosen in the audio player's own range
/// sheet, so they mean what they mean there.
@immutable
class HifzSettings {
  /// "Set" / "each verse" repeat count meaning "until stopped".
  static const int infinite = AudioQueue.infiniteRepeat;

  final AyahPosition from;
  final AyahPosition to;

  /// Teacher → reader pairs per ayah ([infinite]: until Next or Stop).
  final int eachRepeat;

  /// Times through the whole range ([infinite]: until Stop).
  final int setRepeat;

  /// Stop at [to]; when false the lesson carries on past it, like playback.
  final bool onlyRange;

  const HifzSettings({
    required this.from,
    required this.to,
    this.eachRepeat = 1,
    this.setRepeat = 1,
    this.onlyRange = true,
  });

  HifzSettings copyWith({int? eachRepeat, int? setRepeat, bool? onlyRange}) =>
      HifzSettings(
        from: from,
        to: to,
        eachRepeat: eachRepeat ?? this.eachRepeat,
        setRepeat: setRepeat ?? this.setRepeat,
        onlyRange: onlyRange ?? this.onlyRange,
      );
}

enum HifzPhase {
  /// No lesson.
  idle,

  /// Getting the speech model ready (downloading it the first time).
  preparing,

  /// Fetching the teacher's recitation.
  preparingAudio,

  /// The teacher is reciting the current ayah; the reader listens.
  teacher,

  /// The teacher is done: the reader's turn, waiting for them to tap the mic
  /// ([HifzController.startTurn]).
  yourTurn,

  /// The reader's turn: the mic is on and their words are marked on the page.
  student,

  /// The reader's turn ended; the last of their audio is being recognised.
  checking,

  /// A moment showing how the try went before the lesson goes on.
  feedback,

  /// The range is done; its marks stay until Stop.
  done,

  /// Something stopped the lesson; see [HifzController.error].
  error,
}

enum HifzError {
  modelNotConfigured,
  downloadFailed,
  modelFailed,
  micDenied,
  micFailed,
  audioFailed,
}

/// A teacher-led Macalin lesson on the Mushaf, controlled from one card
/// (`MacalinCard`): Stop, the reader's mic, and — at the end — Repeat weak
/// ayahs and Done.
///
/// Per ayah: the teacher (the reader's chosen reciter, at the player's speed)
/// recites it, then the reader taps the mic and repeats it, each word marked
/// green / amber / red on the page as it is heard. That pair runs
/// [HifzSettings.eachRepeat] times; if the last try still has fewer than
/// [HifzLessonRules.passRatio] of the words green, more pairs follow, up to
/// [HifzLessonRules.maxTries] tries in all. Then the next ayah; at the end of
/// the range it starts over [HifzSettings.setRepeat] times — or, without
/// [HifzSettings.onlyRange], carries on into the following ayahs.
///
/// The reader's turn ends when every word has been reached, after a pause in
/// their voice, or when they tap the mic.
class HifzController extends ChangeNotifier {
  final HifzTeacher _teacher;
  final HifzEar _ear;
  final HifzLessonSource _source;

  /// Pause in the reader's voice that ends their turn, once they have spoken.
  /// Generous: a child or an older reader stops to remember the next word.
  static const Duration silenceToFinish = Duration(seconds: 3);

  /// How long to wait for the reader to start before ending the try.
  static const Duration noVoiceTimeout = Duration(seconds: 12);

  /// How long the result of a try is shown before the lesson goes on.
  static const Duration feedbackPause = Duration(milliseconds: 1600);

  /// After the last word is reached, how long to let its tail come through.
  static const Duration endGrace = Duration(milliseconds: 700);

  /// Whether [dispose] disposes the ear too; false when it is shared (the
  /// reader screen lends the same one to Subac and disposes it itself).
  final bool _ownsEar;

  HifzController({
    required HifzTeacher teacher,
    required HifzEar ear,
    required HifzLessonSource source,
    bool ownsEar = true,
  }) : _teacher = teacher,
       _ear = ear,
       _source = source,
       _ownsEar = ownsEar;

  HifzPhase _phase = HifzPhase.idle;
  HifzPhase get phase => _phase;

  /// A lesson is on (running, paused, finished, or stopped by an error).
  bool get isActive => _phase != HifzPhase.idle;

  HifzError? _error;
  HifzError? get error => _error;

  /// Speech model download progress (0..1) while [HifzPhase.preparing]
  /// downloads it; null while it is being opened.
  double? _modelProgress;
  double? get modelProgress => _modelProgress;

  HifzSettings? _settings;
  HifzSettings? get settings => _settings;

  List<HifzAyahProgress> _ayahs = [];
  List<HifzAyahProgress> get ayahs => List.unmodifiable(_ayahs);

  int _index = 0;
  int get currentIndex => _index;
  HifzAyahProgress? get current =>
      _index < _ayahs.length ? _ayahs[_index] : null;

  int _round = 1;

  /// Which pass through the range this is (see [HifzSettings.setRepeat]).
  int get round => _round;

  /// Whether the try just shown in [HifzPhase.feedback] is followed by the
  /// teacher reciting the same ayah again.
  bool _repeatsAyah = false;
  bool get repeatsAyah => _repeatsAyah;

  AyahPosition? _audioReadyThrough;

  Map<(int, int, int), HifzWordStatus>? _marks;

  /// Every marked word of the lesson, keyed by `(surah, ayah, wordPosition)`
  /// — what the page paints. Words not yet recited are left out.
  Map<(int, int, int), HifzWordStatus> get marks => _marks ??= {
    for (final a in _ayahs)
      for (final r in a.results)
        if (r.word.position > 0 &&
            r.status != HifzWordStatus.pending &&
            r.status != HifzWordStatus.skippedOptional)
          (r.word.surah, r.word.ayah, r.word.position): r.status,
  };

  /// How each ayah the lesson is done with went, keyed by `(surah, ayah)` —
  /// the ring the page draws round its number.
  Map<(int, int), HifzAyahGrade> get grades => {
    for (final a in _ayahs) (a.ayah.surah, a.ayah.ayah): ?a.grade,
  };

  /// The ayahs that needed a retry or are still weak — what "Repeat weak
  /// ayahs" goes over.
  List<AyahPosition> get weakAyahs => [
    for (final a in _ayahs)
      if (a.grade == HifzAyahGrade.retried || a.grade == HifzAyahGrade.weak)
        a.ayah,
  ];

  /// How loud the mic hears the reader, 0..1 — what the mic bubble's halo
  /// follows during their turn.
  ValueListenable<double> get voiceLevel => _ear.level;

  bool _micOpen = false;

  /// Whether the lesson has the microphone (or is opening it). Opening the
  /// mic takes audio focus, which the reader would otherwise mistake for a
  /// phone call and stop the lesson over — it checks this first.
  bool get ownsMic => _micOpen;

  /// Bumped whenever the lesson moves on or stops, so callbacks from an
  /// earlier step (the teacher's audio ending, timers) are ignored.
  int _epoch = 0;
  bool _disposed = false;
  Timer? _turnTimer;
  Timer? _endTimer;
  DateTime _turnStarted = DateTime(0);
  Duration _teacherLength = Duration.zero;

  // ---- starting and stopping -------------------------------------------------

  /// Starts opening the speech model ahead of a lesson (the range sheet is
  /// up), so Start rarely has to wait for it.
  void warmUp() => _ear.warmUp();

  /// Starts a lesson with [settings], replacing any lesson already on. With
  /// [only], the lesson takes just those ayahs (in order) rather than the
  /// whole of the settings' range.
  Future<void> start(HifzSettings settings, {List<AyahPosition>? only}) async {
    await _halt();
    final epoch = ++_epoch;
    _settings = settings;
    _error = null;
    _index = 0;
    _round = 1;
    _audioReadyThrough = null;
    _ayahs = [
      for (final p in only ?? _source.between(settings.from, settings.to))
        HifzAyahProgress(p, await _source.wordsOf(p)),
    ]..removeWhere((a) => a.words.isEmpty);
    _marks = null;
    if (epoch != _epoch) return;
    if (_ayahs.isEmpty) return stop();

    // The mic first, so its prompt never lands between teacher and reader.
    if (!await _ear.requestPermission()) return _fail(HifzError.micDenied);
    if (epoch != _epoch) return;

    _modelProgress = null;
    _setPhase(HifzPhase.preparing);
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

    if (!await _prepareAudio(_ayahs.first.ayah, _ayahs.last.ayah, epoch)) {
      return;
    }
    await _teacherTurn();
  }

  /// A new lesson over just the ayahs that needed a retry or are still weak,
  /// once through, with the same repeats.
  Future<void> startWeak() async {
    final s = _settings;
    final weak = weakAyahs;
    if (s == null || weak.isEmpty) return;
    await start(s.copyWith(setRepeat: 1, onlyRange: true), only: weak);
  }

  /// Ends the lesson and clears its marks from the page.
  Future<void> stop() async {
    await _halt();
    _ayahs = [];
    _marks = null;
    _error = null;
    _settings = null;
    _setPhase(HifzPhase.idle);
  }

  /// Stops whatever is sounding or listening, without leaving the lesson.
  Future<void> _halt() async {
    final teaching =
        _phase == HifzPhase.teacher || _phase == HifzPhase.preparingAudio;
    _epoch++;
    _cancelTimers();
    await _ear.cancel();
    _micOpen = false;
    if (teaching) await _teacher.stop();
  }

  // ---- the lesson ------------------------------------------------------------

  Future<bool> _prepareAudio(
    AyahPosition first,
    AyahPosition last,
    int epoch,
  ) async {
    _setPhase(HifzPhase.preparingAudio);
    try {
      await _teacher.prepare(first, last);
    } catch (e) {
      debugPrint('Hifz: recitation download failed: $e');
      if (epoch == _epoch) _fail(HifzError.audioFailed);
      return false;
    }
    if (epoch != _epoch) return false;
    _audioReadyThrough = last;
    return true;
  }

  Future<void> _teacherTurn() async {
    final ayah = current;
    if (ayah == null) return;
    final epoch = ++_epoch;
    final ready = _audioReadyThrough;
    if (ready == null || _isAfter(ayah.ayah, ready)) {
      if (!await _prepareAudio(ayah.ayah, ayah.ayah, epoch)) return;
    }
    _setPhase(HifzPhase.teacher);
    try {
      await _teacher.recite(
        ayah.ayah,
        onEnded: (length) {
          if (epoch != _epoch) return;
          _teacherLength = length;
          // No tap to open the mic: it is already open after the first
          // ayah, and the reader just goes on reciting.
          unawaited(_studentTurn());
        },
      );
    } catch (e) {
      debugPrint('Hifz: teacher playback failed: $e');
      if (epoch == _epoch) _fail(HifzError.audioFailed);
    }
  }

  /// Opens the mic on the reader's turn — the mic button they tap when they
  /// are ready to repeat the ayah.
  Future<void> startTurn() async {
    if (_phase != HifzPhase.yourTurn) return;
    await _studentTurn();
  }

  Future<void> _studentTurn() async {
    final ayah = current;
    if (ayah == null) return;
    final epoch = ++_epoch;
    _setResults(ayah, [
      for (final w in ayah.words) HifzWordResult(w, HifzWordStatus.pending),
    ]);
    _micOpen = true;
    try {
      await _ear.start(ayah.words, (results) {
        if (epoch != _epoch) return;
        _setResults(ayah, results);
        _notify();
        if (_phase == HifzPhase.student &&
            _endTimer == null &&
            HifzLessonRules.reachedEnd(results)) {
          _endTimer = Timer(endGrace, () {
            if (epoch == _epoch) unawaited(finishTurn());
          });
        }
      });
    } on HifzEarException catch (e) {
      _micOpen = false;
      if (epoch == _epoch) _fail(_errorOf(e.error));
      return;
    }
    if (epoch != _epoch) return;
    _turnStarted = clock.now();
    _setPhase(HifzPhase.student);
    _turnTimer = Timer.periodic(const Duration(milliseconds: 200), (_) {
      if (epoch == _epoch) _checkTurnEnd();
    });
  }

  /// Ends the reader's turn on a pause in their voice, when they never
  /// started, or when it has run far longer than the teacher's recitation.
  void _checkTurnEnd() {
    if (_phase != HifzPhase.student || _endTimer != null) return;
    final now = clock.now();
    final elapsed = now.difference(_turnStarted);
    final maxTurn = _teacherLength * 2.5 + const Duration(seconds: 6);
    final lastVoice = _ear.lastVoice;
    if ((lastVoice != null && now.difference(lastVoice) >= silenceToFinish) ||
        (lastVoice == null && elapsed >= noVoiceTimeout) ||
        (_teacherLength > Duration.zero && elapsed >= maxTurn)) {
      unawaited(finishTurn());
    }
  }

  /// Ends the reader's turn now — what tapping the mic does.
  Future<void> finishTurn() async {
    if (_phase != HifzPhase.student) return;
    final ayah = current!;
    final epoch = _epoch;
    _cancelTimers();
    _setPhase(HifzPhase.checking);
    // The mic stays open into the next ayah (see [HifzEar.finish]); it
    // closes when the lesson ends, fails or is stopped.
    final results = await _ear.finish(keepMic: true);
    if (epoch != _epoch || _disposed) return;

    _setResults(
      ayah,
      HifzLessonRules.finalize(results.isEmpty ? ayah.results : results),
    );
    ayah
      ..tries += 1
      ..passed = HifzLessonRules.passed(ayah.results);
    if (!ayah.passed) ayah.hadWeakTry = true;
    _repeatsAyah = _shouldRepeat(ayah);
    _setPhase(HifzPhase.feedback);

    await Future<void>.delayed(feedbackPause);
    if (epoch != _epoch || _disposed) return;
    if (_repeatsAyah) {
      await _teacherTurn();
    } else {
      await _nextAyah(epoch: epoch);
    }
  }

  /// Another teacher → reader pair on the same ayah? Yes until
  /// [HifzSettings.eachRepeat] pairs are done, then while the latest try
  /// falls short and tries remain.
  bool _shouldRepeat(HifzAyahProgress ayah) {
    final each = _settings!.eachRepeat;
    if (each == HifzSettings.infinite) return true;
    if (ayah.tries < each) return true;
    return !ayah.passed && ayah.tries < HifzLessonRules.maxTries;
  }

  Future<void> _nextAyah({required int epoch}) async {
    final s = _settings!;
    // The lesson is done with this ayah: its grade (the ring) is final.
    current?.settled = true;
    _marks = null;
    if (_index + 1 < _ayahs.length) {
      _index++;
      _resetAyah(current!, keepWeakHistory: true);
      return _teacherTurn();
    }
    if (!s.onlyRange) {
      final after = _source.after(_ayahs.last.ayah);
      if (after != null) {
        final words = await _source.wordsOf(after);
        if (epoch != _epoch) return;
        _ayahs.add(HifzAyahProgress(after, words));
        _index++;
        return _teacherTurn();
      }
    } else if (s.setRepeat == HifzSettings.infinite || _round < s.setRepeat) {
      _round++;
      _index = 0;
      for (final a in _ayahs) {
        // A weak try in an earlier pass still counts: the ring should show
        // which ayahs were hard, not just how the last pass went.
        _resetAyah(a, keepWeakHistory: true);
      }
      _marks = null;
      return _teacherTurn();
    }
    _micOpen = false;
    unawaited(_ear.cancel());
    _setPhase(HifzPhase.done);
  }

  /// Clears [a]'s tries for another go. A weak try earlier in the lesson is
  /// kept with [keepWeakHistory] — the ring shows which ayahs were hard
  /// across the whole lesson, not just the last go.
  void _resetAyah(HifzAyahProgress a, {bool keepWeakHistory = false}) {
    a
      ..tries = 0
      ..passed = false
      ..hadWeakTry = keepWeakHistory && a.hadWeakTry
      ..settled = false
      ..results = [
        for (final w in a.words) HifzWordResult(w, HifzWordStatus.pending),
      ];
    _marks = null;
  }

  void _setResults(HifzAyahProgress ayah, List<HifzWordResult> results) {
    ayah.results = results;
    _marks = null;
  }

  static bool _isAfter(AyahPosition a, AyahPosition b) =>
      a.surah > b.surah || (a.surah == b.surah && a.ayah > b.ayah);

  static HifzError _errorOf(HifzEarError e) => switch (e) {
    HifzEarError.modelNotConfigured => HifzError.modelNotConfigured,
    HifzEarError.downloadFailed => HifzError.downloadFailed,
    HifzEarError.modelFailed => HifzError.modelFailed,
    HifzEarError.micDenied => HifzError.micDenied,
    HifzEarError.micFailed => HifzError.micFailed,
  };

  void _cancelTimers() {
    _turnTimer?.cancel();
    _turnTimer = null;
    _endTimer?.cancel();
    _endTimer = null;
  }

  void _fail(HifzError error) {
    _cancelTimers();
    _micOpen = false;
    unawaited(_ear.cancel());
    _error = error;
    _setPhase(HifzPhase.error);
  }

  void _setPhase(HifzPhase phase) {
    if (phase != _phase) {
      debugPrint(
        'Macalin: ${_phase.name} -> ${phase.name}'
        '${current == null ? '' : ' (ayah ${current!.ayah.surah}:${current!.ayah.ayah}, try ${current!.tries + 1})'}',
      );
    }
    _phase = phase;
    _notify();
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    final teaching =
        _phase == HifzPhase.teacher || _phase == HifzPhase.preparingAudio;
    _disposed = true;
    _epoch++;
    _cancelTimers();
    unawaited(_ear.cancel());
    if (teaching) unawaited(_teacher.stop());
    if (_ownsEar) _ear.dispose();
    super.dispose();
  }
}
