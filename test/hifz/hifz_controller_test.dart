// The teacher-led Hifz lesson flow, with a fake teacher (audio) and a fake
// ear (mic + speech model), on a fake clock: who recites what, in which
// order, and how repeats, retries, Set repeat, "only this range", pause,
// Next / Previous, silence and Stop steer it.
import 'dart:async';

import 'package:clock/clock.dart';
import 'package:fake_async/fake_async.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_app/features/audio/domain/ayah_position.dart';
import 'package:quran_app/features/hifz/data/hifz_block_repository.dart';
import 'package:quran_app/features/hifz/data/hifz_controller.dart';
import 'package:quran_app/features/hifz/data/hifz_ear.dart';
import 'package:quran_app/features/hifz/data/hifz_teacher.dart';
import 'package:quran_app/features/hifz/domain/hifz_lesson.dart';
import 'package:quran_app/features/hifz/domain/hifz_word.dart';

String _p(AyahPosition a) => '${a.surah}:${a.ayah}';

class FakeTeacher implements HifzTeacher {
  final log = <String>[];
  Timer? _playing;

  /// How long the teacher takes to recite an ayah.
  static const length = Duration(seconds: 3);

  @override
  Future<void> prepare(AyahPosition first, AyahPosition last) async =>
      log.add('prepare ${_p(first)}-${_p(last)}');

  @override
  Future<void> recite(AyahPosition ayah, {required void Function(Duration) onEnded}) async {
    log.add('recite ${_p(ayah)}');
    _playing = Timer(length, () => onEnded(length));
  }

  @override
  Future<void> stop() async {
    _playing?.cancel();
    log.add('stop');
  }

  List<String> get recited => [
        for (final e in log)
          if (e.startsWith('recite ')) e.substring(7),
      ];
}

/// How the reader does on one turn.
enum Try { good, bad, silent }

class FakeEar implements HifzEar {
  bool permission = true;
  HifzEarError? prepareError;
  final List<Try> script;
  Try fallback;
  int turns = 0;
  Timer? _speaking;
  List<HifzWordResult> _last = const [];
  DateTime? _lastVoice;

  FakeEar({this.script = const [], this.fallback = Try.good});

  @override
  void warmUp() {}

  @override
  Future<void> prepare({void Function(double)? onDownload, VoidCallback? onLoading}) async {
    if (prepareError != null) throw HifzEarException(prepareError!);
    onDownload?.call(0.5);
    onLoading?.call();
  }

  @override
  Future<bool> requestPermission() async => permission;

  @override
  Future<void> start(List<HifzWord> words, void Function(List<HifzWordResult>) onUpdate) async {
    final kind = turns < script.length ? script[turns] : fallback;
    turns++;
    _lastVoice = null;
    _last = [for (final w in words) HifzWordResult(w, HifzWordStatus.pending)];
    if (kind == Try.silent) return;
    // The reader speaks for a second, then the recogniser reports.
    _speaking = Timer(const Duration(seconds: 1), () {
      _lastVoice = clock.now();
      _last = [
        for (var i = 0; i < words.length; i++)
          HifzWordResult(
            words[i],
            kind == Try.good || i == 0 ? HifzWordStatus.correct : HifzWordStatus.pending,
          ),
      ];
      onUpdate(_last);
    });
  }

  @override
  Future<List<HifzWordResult>> finish() async {
    _speaking?.cancel();
    return _last;
  }

  @override
  Future<void> cancel() async => _speaking?.cancel();

  @override
  DateTime? get lastVoice => _lastVoice;

  @override
  final ValueNotifier<double> level = ValueNotifier(0);

  @override
  void dispose() {}
}

/// Surah 1 (7 ayahs) and Surah 2 (286), three words per ayah.
class FakeSource implements HifzLessonSource {
  static const counts = {1: 7, 2: 286};

  @override
  List<AyahPosition> between(AyahPosition from, AyahPosition to) => [
        for (var s = from.surah; s <= to.surah; s++)
          for (var a = s == from.surah ? from.ayah : 1; a <= (s == to.surah ? to.ayah : counts[s]!); a++)
            AyahPosition(s, a),
      ];

  @override
  AyahPosition? after(AyahPosition pos) {
    if (pos.ayah < counts[pos.surah]!) return AyahPosition(pos.surah, pos.ayah + 1);
    return counts.containsKey(pos.surah + 1) ? AyahPosition(pos.surah + 1, 1) : null;
  }

  @override
  Future<List<HifzWord>> wordsOf(AyahPosition pos) async => [
        for (var i = 0; i < 3; i++)
          HifzWord(index: i, display: 'w$i', letters: 'ب', surah: pos.surah, ayah: pos.ayah, position: i + 1),
      ];
}

void main() {
  late FakeTeacher teacher;
  late FakeEar ear;
  late HifzController hifz;

  void setUpLesson({List<Try> script = const [], Try fallback = Try.good}) {
    teacher = FakeTeacher();
    ear = FakeEar(script: script, fallback: fallback);
    hifz = HifzController(teacher: teacher, ear: ear, source: FakeSource());
  }

  HifzSettings range(int fromAyah, int toAyah, {int each = 1, int set = 1, bool only = true}) => HifzSettings(
        from: AyahPosition(1, fromAyah),
        to: AyahPosition(1, toAyah),
        eachRepeat: each,
        setRepeat: set,
        onlyRange: only,
      );

  test('teacher recites, then the reader; a good ayah moves on; the range ends done', () {
    fakeAsync((async) {
      setUpLesson();
      hifz.start(range(1, 2));
      async.flushMicrotasks();
      expect(teacher.log.first, 'prepare 1:1-1:2');
      expect(hifz.phase, HifzPhase.teacher);

      async.elapse(FakeTeacher.length);
      expect(hifz.phase, HifzPhase.student, reason: 'mic opens when the teacher stops');

      async.elapse(const Duration(seconds: 1)); // reader recites every word
      expect(hifz.marks[(1, 1, 1)], HifzWordStatus.correct);
      async.elapse(HifzController.endGrace);
      expect(hifz.phase, HifzPhase.feedback);
      expect(hifz.current!.passed, isTrue);

      async.elapse(const Duration(seconds: 30));
      expect(teacher.recited, ['1:1', '1:2']);
      expect(hifz.phase, HifzPhase.done);
      expect(hifz.ayahs.every((a) => a.passed), isTrue);
    });
  });

  test('a weak try: the teacher recites again, three tries at most, then next', () {
    fakeAsync((async) {
      setUpLesson(fallback: Try.bad);
      hifz.start(range(1, 1));
      async.elapse(const Duration(minutes: 2));
      expect(teacher.recited, ['1:1', '1:1', '1:1']);
      expect(hifz.ayahs.single.tries, 3);
      expect(hifz.ayahs.single.passed, isFalse);
      expect(hifz.marks[(1, 1, 2)], HifzWordStatus.missed, reason: 'never-reached words end red');
      expect(hifz.phase, HifzPhase.done);
    });
  });

  test('a weak try followed by a good one stops retrying', () {
    fakeAsync((async) {
      setUpLesson(script: [Try.bad, Try.good]);
      hifz.start(range(1, 1));
      async.elapse(const Duration(minutes: 2));
      expect(teacher.recited, ['1:1', '1:1']);
      expect(hifz.ayahs.single.passed, isTrue);
    });
  });

  test('"each verse ×2": two teacher → reader pairs per ayah', () {
    fakeAsync((async) {
      setUpLesson();
      hifz.start(range(1, 2, each: 2));
      async.elapse(const Duration(minutes: 2));
      expect(teacher.recited, ['1:1', '1:1', '1:2', '1:2']);
      expect(ear.turns, 4);
    });
  });

  test('"set ×2": the whole range twice', () {
    fakeAsync((async) {
      setUpLesson();
      hifz.start(range(1, 2, set: 2));
      async.elapse(const Duration(minutes: 2));
      expect(teacher.recited, ['1:1', '1:2', '1:1', '1:2']);
      expect(hifz.round, 2);
      expect(hifz.phase, HifzPhase.done);
    });
  });

  test('without "only this range" the lesson carries on past To, across Surahs', () {
    fakeAsync((async) {
      setUpLesson();
      hifz.start(range(6, 6, only: false));
      async.elapse(const Duration(seconds: 25));
      expect(teacher.recited.take(3), ['1:6', '1:7', '2:1']);
      expect(teacher.log, contains('prepare 2:1-2:1'), reason: 'audio fetched as it goes');
      expect(hifz.phase, isNot(HifzPhase.done));
      hifz.stop();
      async.flushMicrotasks();
    });
  });

  test('silence ends the turn; never speaking times out; both count as a try', () {
    fakeAsync((async) {
      setUpLesson(script: [Try.silent, Try.bad, Try.good]);
      hifz.start(range(1, 1));
      async.elapse(FakeTeacher.length);
      expect(hifz.phase, HifzPhase.student);
      async.elapse(HifzController.noVoiceTimeout + const Duration(milliseconds: 400));
      expect(hifz.phase, HifzPhase.feedback, reason: 'no voice for 8 s');
      expect(hifz.repeatsAyah, isTrue);

      async.elapse(HifzController.feedbackPause + FakeTeacher.length);
      expect(hifz.phase, HifzPhase.student);
      async.elapse(const Duration(seconds: 1)); // speaks one word...
      expect(hifz.phase, HifzPhase.student);
      async.elapse(HifzController.silenceToFinish + const Duration(milliseconds: 400));
      expect(hifz.phase, HifzPhase.feedback, reason: '...then 2 s of silence');

      async.elapse(const Duration(minutes: 1));
      expect(teacher.recited, ['1:1', '1:1', '1:1']);
      expect(hifz.ayahs.single.passed, isTrue);
    });
  });

  test('tapping the mic ends the turn at once', () {
    fakeAsync((async) {
      setUpLesson(fallback: Try.silent);
      hifz.start(range(1, 1));
      async.elapse(FakeTeacher.length + const Duration(seconds: 1));
      hifz.finishTurn();
      async.flushMicrotasks();
      expect(hifz.phase, HifzPhase.feedback);
      hifz.stop();
      async.flushMicrotasks();
    });
  });

  test('pause stops the teacher; resume starts the ayah again from the teacher', () {
    fakeAsync((async) {
      setUpLesson();
      hifz.start(range(1, 2));
      async.elapse(const Duration(seconds: 1));
      hifz.togglePause();
      async.flushMicrotasks();
      expect(hifz.isPaused, isTrue);
      expect(hifz.isRunning, isFalse);
      expect(teacher.log.last, 'stop');
      async.elapse(const Duration(seconds: 30));
      expect(teacher.recited, ['1:1'], reason: 'nothing happens while paused');

      hifz.togglePause();
      async.flushMicrotasks();
      expect(teacher.recited, ['1:1', '1:1']);
      async.elapse(const Duration(minutes: 1));
      expect(hifz.phase, HifzPhase.done);
    });
  });

  test('Next skips to the next ayah; Previous goes back with fresh tries', () {
    fakeAsync((async) {
      setUpLesson();
      hifz.start(range(1, 3));
      async.elapse(const Duration(seconds: 1));
      hifz.next();
      async.flushMicrotasks();
      expect(hifz.current!.ayah, const AyahPosition(1, 2));
      hifz.previous();
      async.flushMicrotasks();
      expect(hifz.current!.ayah, const AyahPosition(1, 1));
      expect(hifz.current!.tries, 0);
      expect(teacher.recited, ['1:1', '1:2', '1:1']);
      hifz.stop();
      async.flushMicrotasks();
    });
  });

  test('changing "each verse" mid-lesson applies from the next try', () {
    fakeAsync((async) {
      setUpLesson();
      hifz.start(range(1, 1));
      async.elapse(const Duration(seconds: 1));
      hifz.setEachRepeat(2);
      async.elapse(const Duration(minutes: 1));
      expect(teacher.recited, ['1:1', '1:1']);
    });
  });

  test('Stop ends the lesson: teacher stopped, marks cleared, idle', () {
    fakeAsync((async) {
      setUpLesson();
      hifz.start(range(1, 2));
      async.elapse(FakeTeacher.length + const Duration(seconds: 1));
      expect(hifz.marks, isNotEmpty);
      hifz.stop();
      async.flushMicrotasks();
      expect(hifz.phase, HifzPhase.idle);
      expect(hifz.isActive, isFalse);
      expect(hifz.marks, isEmpty);
      async.elapse(const Duration(minutes: 1));
      expect(teacher.recited, ['1:1'], reason: 'nothing runs after Stop');
    });
  });

  test('no mic permission: an error, nothing recited', () {
    fakeAsync((async) {
      setUpLesson();
      ear.permission = false;
      hifz.start(range(1, 1));
      async.flushMicrotasks();
      expect(hifz.phase, HifzPhase.error);
      expect(hifz.error, HifzError.micDenied);
      expect(teacher.recited, isEmpty);
    });
  });

  test('a failed model download is reported', () {
    fakeAsync((async) {
      setUpLesson();
      ear.prepareError = HifzEarError.downloadFailed;
      hifz.start(range(1, 1));
      async.flushMicrotasks();
      expect(hifz.error, HifzError.downloadFailed);
    });
  });

  test('each finished ayah gets a ring: good, retried or weak', () {
    fakeAsync((async) {
      // 1:1 right first time; 1:2 weak then right; 1:3 weak three times.
      setUpLesson(script: [Try.good, Try.bad, Try.good, Try.bad, Try.bad, Try.bad]);
      hifz.start(range(1, 3));
      async.elapse(FakeTeacher.length + const Duration(seconds: 2));
      expect(hifz.grades, isEmpty, reason: 'no ring while the ayah is still on');
      async.elapse(const Duration(minutes: 3));
      expect(hifz.phase, HifzPhase.done);
      expect(hifz.grades, {
        (1, 1): HifzAyahGrade.good,
        (1, 2): HifzAyahGrade.retried,
        (1, 3): HifzAyahGrade.weak,
      });
      expect(hifz.weakAyahs, [const AyahPosition(1, 2), const AyahPosition(1, 3)]);
    });
  });

  test('"Repeat weak ayahs" runs a lesson over just those ayahs', () {
    fakeAsync((async) {
      setUpLesson(script: [Try.good, Try.bad, Try.good, Try.good]);
      hifz.start(range(1, 3, set: 2));
      async.elapse(const Duration(minutes: 3));
      expect(hifz.phase, HifzPhase.done);
      expect(hifz.weakAyahs, [const AyahPosition(1, 2)]);

      teacher.log.clear();
      hifz.startWeak();
      async.elapse(const Duration(minutes: 1));
      expect(teacher.recited, ['1:2'], reason: 'only the weak ayah, once through');
      expect(hifz.ayahs.map((a) => a.ayah), [const AyahPosition(1, 2)]);
      expect(hifz.phase, HifzPhase.done);
    });
  });

  test('the mic level comes from the ear', () {
    setUpLesson();
    ear.level.value = 0.6;
    expect(hifz.voiceLevel.value, 0.6);
  });
}
