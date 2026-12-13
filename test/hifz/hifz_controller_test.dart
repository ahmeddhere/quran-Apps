// The teacher-led Hifz lesson flow, with a fake teacher (audio) and a fake
// ear (mic + speech model), on a fake clock: who recites what, in which
// order, and how repeats, retries, Set repeat, "only this range", pause,
// Next / Previous, silence and Stop steer it.
import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_app/features/audio/domain/ayah_position.dart';
import 'package:quran_app/features/hifz/data/hifz_controller.dart';
import 'package:quran_app/features/hifz/data/hifz_ear.dart';
import 'package:quran_app/features/hifz/domain/hifz_lesson.dart';
import 'package:quran_app/features/hifz/domain/hifz_word.dart';

import 'hifz_fakes.dart';

void main() {
  late FakeTeacher teacher;
  late FakeEar ear;
  late HifzController hifz;

  void setUpLesson({List<Try> script = const [], Try fallback = Try.good}) {
    teacher = FakeTeacher();
    ear = FakeEar(script: script, fallback: fallback);
    hifz = HifzController(teacher: teacher, ear: ear, source: FakeSource());
    // A reader who taps the mic as soon as it is their turn.
    hifz.addListener(() {
      if (hifz.phase == HifzPhase.yourTurn) hifz.startTurn();
    });
  }

  HifzSettings range(
    int fromAyah,
    int toAyah, {
    int each = 1,
    int set = 1,
    bool only = true,
  }) => HifzSettings(
    from: AyahPosition(1, fromAyah),
    to: AyahPosition(1, toAyah),
    eachRepeat: each,
    setRepeat: set,
    onlyRange: only,
  );

  test(
    'teacher recites, then the reader; a good ayah moves on; the range ends done',
    () {
      fakeAsync((async) {
        setUpLesson();
        hifz.start(range(1, 2));
        async.flushMicrotasks();
        expect(teacher.log.first, 'prepare 1:1-1:2');
        expect(hifz.phase, HifzPhase.teacher);

        async.elapse(FakeTeacher.length);
        expect(
          hifz.phase,
          HifzPhase.student,
          reason: 'mic opens when the teacher stops',
        );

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
    },
  );

  test(
    'a weak try: the teacher recites again, three tries at most, then next',
    () {
      fakeAsync((async) {
        setUpLesson(fallback: Try.bad);
        hifz.start(range(1, 1));
        async.elapse(const Duration(minutes: 2));
        expect(teacher.recited, ['1:1', '1:1', '1:1']);
        expect(hifz.ayahs.single.tries, 3);
        expect(hifz.ayahs.single.passed, isFalse);
        expect(
          hifz.marks[(1, 1, 2)],
          HifzWordStatus.missed,
          reason: 'never-reached words end red',
        );
        expect(hifz.phase, HifzPhase.done);
      });
    },
  );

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

  test(
    'without "only this range" the lesson carries on past To, across Surahs',
    () {
      fakeAsync((async) {
        setUpLesson();
        hifz.start(range(6, 6, only: false));
        async.elapse(const Duration(seconds: 25));
        expect(teacher.recited.take(3), ['1:6', '1:7', '2:1']);
        expect(
          teacher.log,
          contains('prepare 2:1-2:1'),
          reason: 'audio fetched as it goes',
        );
        expect(hifz.phase, isNot(HifzPhase.done));
        hifz.stop();
        async.flushMicrotasks();
      });
    },
  );

  test(
    'silence ends the turn; never speaking times out; both count as a try',
    () {
      fakeAsync((async) {
        setUpLesson(script: [Try.silent, Try.bad, Try.good]);
        hifz.start(range(1, 1));
        async.elapse(FakeTeacher.length);
        expect(hifz.phase, HifzPhase.student);
        async.elapse(
          HifzController.noVoiceTimeout + const Duration(milliseconds: 400),
        );
        expect(hifz.phase, HifzPhase.feedback, reason: 'no voice for 8 s');
        expect(hifz.repeatsAyah, isTrue);

        async.elapse(HifzController.feedbackPause + FakeTeacher.length);
        expect(hifz.phase, HifzPhase.student);
        async.elapse(const Duration(seconds: 1)); // speaks one word...
        expect(hifz.phase, HifzPhase.student);
        async.elapse(
          HifzController.silenceToFinish + const Duration(milliseconds: 400),
        );
        expect(
          hifz.phase,
          HifzPhase.feedback,
          reason: '...then 2 s of silence',
        );

        async.elapse(const Duration(minutes: 1));
        expect(teacher.recited, ['1:1', '1:1', '1:1']);
        expect(hifz.ayahs.single.passed, isTrue);
      });
    },
  );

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
      setUpLesson(
        script: [Try.good, Try.bad, Try.good, Try.bad, Try.bad, Try.bad],
      );
      hifz.start(range(1, 3));
      async.elapse(FakeTeacher.length + const Duration(seconds: 2));
      expect(
        hifz.grades,
        isEmpty,
        reason: 'no ring while the ayah is still on',
      );
      async.elapse(const Duration(minutes: 3));
      expect(hifz.phase, HifzPhase.done);
      expect(hifz.grades, {
        (1, 1): HifzAyahGrade.good,
        (1, 2): HifzAyahGrade.retried,
        (1, 3): HifzAyahGrade.weak,
      });
      expect(hifz.weakAyahs, [
        const AyahPosition(1, 2),
        const AyahPosition(1, 3),
      ]);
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
      expect(teacher.recited, [
        '1:2',
      ], reason: 'only the weak ayah, once through');
      expect(hifz.ayahs.map((a) => a.ayah), [const AyahPosition(1, 2)]);
      expect(hifz.phase, HifzPhase.done);
    });
  });

  test('the mic level comes from the ear', () {
    setUpLesson();
    ear.level.value = 0.6;
    expect(hifz.voiceLevel.value, 0.6);
  });

  test(
    'the lesson owns the mic from the moment it starts opening it until the lesson ends',
    () {
      fakeAsync((async) {
        setUpLesson(fallback: Try.silent);
        ear.startDelay = const Duration(seconds: 2); // opening the mic is slow
        hifz.start(range(1, 1));
        async.elapse(const Duration(seconds: 1));
        expect(hifz.phase, HifzPhase.teacher);
        expect(hifz.ownsMic, isFalse, reason: 'the teacher is still reciting');

        async.elapse(FakeTeacher.length);
        // The teacher has finished and the mic is being opened — the moment the
        // platform reports "another app took audio focus" — while the phase is
        // still "teacher". The reader must not take that for a phone call.
        expect(
          hifz.ownsMic,
          isTrue,
          reason: 'ignore the audio-focus event our own mic causes',
        );

        async.elapse(const Duration(seconds: 3));
        expect(hifz.phase, HifzPhase.student);
        expect(hifz.ownsMic, isTrue);

        hifz.finishTurn();
        async.elapse(const Duration(milliseconds: 100));
        expect(ear.finishes, [
          true,
        ], reason: 'the turn ends with the mic kept open');
        expect(
          hifz.ownsMic,
          isTrue,
          reason: 'the mic stays open between ayahs',
        );
        hifz.stop();
        async.flushMicrotasks();
        expect(hifz.ownsMic, isFalse, reason: 'stopping the lesson closes it');
      });
    },
  );

  test("after the teacher, the reader's turn starts by itself — no tap", () {
    fakeAsync((async) {
      teacher = FakeTeacher();
      ear = FakeEar();
      hifz = HifzController(teacher: teacher, ear: ear, source: FakeSource());
      hifz.start(range(1, 1));
      async.flushMicrotasks();
      async.elapse(FakeTeacher.length);
      async.flushMicrotasks();
      expect(hifz.phase, HifzPhase.student);
      expect(ear.turns, 1);
      hifz.stop();
      async.flushMicrotasks();
    });
  });
}
