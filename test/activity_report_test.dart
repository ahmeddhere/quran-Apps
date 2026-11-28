import 'package:clock/clock.dart';
import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_app/features/activity/domain/activity_log.dart';
import 'package:quran_app/features/activity/domain/activity_report.dart';
import 'package:quran_app/features/activity/domain/activity_repository.dart';
import 'package:quran_app/features/activity/presentation/activity_provider.dart';
import 'package:quran_app/features/adkar/domain/adkar.dart';
import 'package:quran_app/features/quran/domain/quran_page.dart';
import 'package:quran_app/features/quran/domain/surah.dart';
import 'package:quran_app/features/tasbih/domain/tasbih_period.dart';

class _MemoryRepo implements ActivityRepository {
  Map<String, ActivityDay> saved = {};
  KhatmaProgress khatma = KhatmaProgress();

  @override
  Map<String, ActivityDay> loadDays() => {};
  @override
  KhatmaProgress loadKhatma() => khatma;
  @override
  Future<void> saveDays(Map<String, ActivityDay> days) async => saved = {
    for (final e in days.entries) e.key: ActivityDay.fromJson(e.value.toJson()),
  };
  @override
  Future<void> saveKhatma(KhatmaProgress k) async => khatma = k;
}

ActivityReport _report(
  Map<String, ActivityDay> days, {
  AdkarCategory? morning,
  Map<String, Map<String, TasbihDayEntry>> tasbih = const {},
}) => ActivityReport(
  days: days,
  tasbihLog: tasbih,
  khatma: KhatmaProgress(),
  today: DateTime(2026, 11, 21),
  morning: morning,
);

Surah _surah(int n, int ayahs) => Surah(
  number: n,
  arabicName: '',
  transliteration: '',
  meaning: '',
  ayahCount: ayahs,
  revelationType: RevelationType.meccan,
  startPage: n,
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('periods', () {
    test('a week starts on Saturday', () {
      final week = daysOf(ReportPeriod.week, DateTime(2026, 11, 18)); // Wed
      expect(week.first, DateTime(2026, 11, 14)); // Sat
      expect(week.last, DateTime(2026, 11, 20));
    });

    test('a month holds all its days', () {
      expect(daysOf(ReportPeriod.month, DateTime(2026, 2, 10)).length, 28);
      expect(
        shiftPeriod(ReportPeriod.month, DateTime(2026, 1, 31), 1),
        DateTime(2026, 2),
      );
    });
  });

  group('streaks', () {
    Map<String, ActivityDay> pagesOn(List<DateTime> ds) => {
      for (final d in ds) activityDayKey(d): ActivityDay(quranPages: {1}),
    };

    test('a streak not yet extended today is still counted', () {
      final r = _report(
        pagesOn([
          DateTime(2026, 11, 18),
          DateTime(2026, 11, 19),
          DateTime(2026, 11, 20),
        ]),
      );
      expect(r.currentStreak(r.quranActiveOn), 3);
    });

    test('a missed day breaks it; the best run is remembered', () {
      final r = _report(
        pagesOn([
          DateTime(2026, 11),
          DateTime(2026, 11, 2),
          DateTime(2026, 11, 3),
          DateTime(2026, 11, 4),
          DateTime(2026, 11, 19),
          DateTime(2026, 11, 21),
        ]),
      );
      expect(r.currentStreak(r.quranActiveOn), 1);
      expect(r.bestStreak(r.quranActiveOn), 4);
    });
  });

  test('adkar completion is judged against each dhikr target that day', () {
    const morning = AdkarCategory(
      id: -1,
      name: 'm',
      items: [
        AdkarDhikr(id: 1, text: 'a', count: 3),
        AdkarDhikr(id: 2, text: 'b'),
      ],
    );
    final day = DateTime(2026, 11, 21);
    final r = _report({
      activityDayKey(day): ActivityDay(
        adkarTaps: {
          -1: {1: 3},
        },
      ),
    }, morning: morning);
    expect(r.categoryProgressOn(morning, day), closeTo(0.75, 1e-9));
    expect(r.morningDoneOn(day), isFalse);
  });

  test('tasbih totals come from its own daily log', () {
    final r = _report(
      {},
      tasbih: {
        'subhanallah': {
          '2026-11-21': const TasbihDayEntry(taps: 33, completions: 1),
        },
        'alhamdulillah': {'2026-11-21': const TasbihDayEntry(taps: 10)},
      },
    );
    final d = DateTime(2026, 11, 21);
    expect(r.tasbihTapsOn(d), 43);
    expect(r.tasbihCompletionsOn(d), 1);
    expect(r.tasbihByDhikr([d]), {'subhanallah': 33, 'alhamdulillah': 10});
  });

  test('page facts count ayahs and surahs per page', () {
    final facts = QuranPageFacts.from(
      const [
        QuranPage(
          pageNumber: 1,
          startSurahId: 1,
          startAyahNumber: 1,
          juzNumber: 1,
        ),
        QuranPage(
          pageNumber: 2,
          startSurahId: 2,
          startAyahNumber: 1,
          juzNumber: 1,
        ),
        QuranPage(
          pageNumber: 3,
          startSurahId: 2,
          startAyahNumber: 6,
          juzNumber: 1,
        ),
      ],
      [_surah(1, 7), _surah(2, 286)],
    );
    expect(facts.ayahsOn(1), 7);
    expect(facts.ayahsOn(2), 5);
    expect(facts.surahsOn(2), [2]);
  });

  group('recording', () {
    test('a page only counts after it stays on screen', () {
      fakeAsync((async) {
        withClock(async.getClock(DateTime(2026, 11, 21, 9)), () {
          final repo = _MemoryRepo();
          final p = ActivityProvider(repo, isForeground: () => true);
          p.quranPageShown(10);
          async.elapse(const Duration(seconds: 30));
          p.quranPageShown(11); // moved on before 10 counted
          async.elapse(
            const Duration(seconds: ActivityProvider.quranDwellSeconds + 1),
          );
          expect(p.dayOf(DateTime(2026, 11, 21))!.quranPages, {11});
          expect(p.khatma.pages, {11});
          async.elapse(const Duration(seconds: 2));
          expect(repo.saved['2026-11-21']!.quranPages, {11});
          p.dispose();
        });
      });
    });

    test('a covered reader does not count the page', () {
      fakeAsync((async) {
        withClock(async.getClock(DateTime(2026, 11, 21, 9)), () {
          var visible = false;
          final p = ActivityProvider(_MemoryRepo(), isForeground: () => true)
            ..quranVisible = (() => visible);
          p.quranPageShown(5);
          async.elapse(const Duration(minutes: 5));
          expect(p.dayOf(DateTime(2026, 11, 21)), isNull);
          visible = true;
          async.elapse(
            const Duration(seconds: ActivityProvider.quranDwellSeconds + 1),
          );
          expect(p.dayOf(DateTime(2026, 11, 21))!.quranPages, {5});
          p.dispose();
        });
      });
    });

    test('reading every page completes a Khatma and starts the next', () {
      fakeAsync((async) {
        withClock(async.getClock(DateTime(2026, 11, 21, 9)), () {
          final repo = _MemoryRepo()
            ..khatma = KhatmaProgress(
              started: DateTime(2026, 11),
              pages: {for (var i = 1; i < 604; i++) i},
            );
          final p = ActivityProvider(repo, isForeground: () => true);
          p.quranPageShown(604);
          async.elapse(
            const Duration(seconds: ActivityProvider.quranDwellSeconds + 1),
          );
          expect(p.khatma.completed.single.days, 21);
          expect(p.khatma.pages, isEmpty);
          expect(p.khatma.started, isNull);
          p.dispose();
        });
      });
    });

    test('adkar taps and undos are logged per day', () {
      withClock(Clock.fixed(DateTime(2026, 11, 21, 7)), () {
        final p = ActivityProvider(_MemoryRepo(), isForeground: () => true);
        const cat = AdkarCategory(
          id: 4,
          name: 'c',
          items: [AdkarDhikr(id: 9, text: 't', count: 1)],
        );
        p.adkarCounted(cat, cat.items.first, 1, categoryDone: true);
        p.adkarCounted(cat, cat.items.first, 1, categoryDone: true);
        p.adkarCounted(cat, cat.items.first, -1, categoryDone: false);
        final day = p.dayOf(DateTime(2026, 11, 21))!;
        expect(day.adkarTaps[4], {9: 1});
        expect(day.adkarCompleted, {4});
        p.dispose();
      });
    });

    test('a dhikr read in the reader counts its full repetitions', () {
      fakeAsync((async) {
        withClock(Clock.fixed(DateTime(2026, 11, 21, 7)), () {
          final repo = _MemoryRepo();
          final p = ActivityProvider(repo, isForeground: () => true);
          const cat = AdkarCategory(
            id: -1,
            name: 'morning',
            items: [
              AdkarDhikr(id: 1, text: 'a', count: 3),
              AdkarDhikr(id: 2, text: 'b'),
            ],
          );
          p.adkarRead(cat, cat.items.first);
          p.adkarRead(cat, cat.items.first);
          var day = p.dayOf(DateTime(2026, 11, 21))!;
          expect(day.adkarTaps[-1], {1: 3});
          expect(day.adkarCompleted, isEmpty);
          p.adkarRead(cat, cat.items.last);
          day = p.dayOf(DateTime(2026, 11, 21))!;
          expect(day.adkarTaps[-1], {1: 3, 2: 1});
          expect(day.adkarCompleted, {-1});
          final report = ActivityReport(
            days: p.days,
            tasbihLog: const {},
            khatma: p.khatma,
            today: p.now,
            morning: cat,
          );
          expect(report.morningDoneOn(report.today), isTrue);
          expect(report.adkarTapsOn(report.today), 4);
          async.elapse(const Duration(seconds: 2));
          expect(repo.saved['2026-11-21']?.adkarCompleted, {-1});
          p.dispose();
        });
      });
    });
  });

  test('a day survives a JSON round trip', () {
    final day = ActivityDay(
      quranPages: {3, 1},
      hadiths: {
        2: {'k1', 'k2'},
      },
      adkarTaps: {
        -1: {80: 3},
      },
      adkarCompleted: {-1},
    );
    final back = ActivityDay.fromJson(day.toJson());
    expect(back.quranPages, {1, 3});
    expect(back.hadithCount, 2);
    expect(back.adkarTaps[-1], {80: 3});
    expect(back.adkarCompleted, {-1});
  });
}
