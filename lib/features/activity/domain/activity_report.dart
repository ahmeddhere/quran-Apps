import '../../../core/constants/mushaf.dart';
import '../../adkar/domain/adkar.dart';
import '../../quran/domain/quran_page.dart';
import '../../quran/domain/surah.dart';
import '../../tasbih/domain/tasbih_period.dart';
import 'activity_log.dart';

/// The span a report covers.
enum ReportPeriod { day, week, month }

DateTime dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

/// The days [period] covers around [anchor], first to last. Weeks start on
/// Saturday, as Tasbih's weekly reset does.
List<DateTime> daysOf(ReportPeriod period, DateTime anchor) {
  final day = dateOnly(anchor);
  switch (period) {
    case ReportPeriod.day:
      return [day];
    case ReportPeriod.week:
      final start = TasbihPeriod.startOfWeek(day);
      return [
        for (var i = 0; i < 7; i++)
          DateTime(start.year, start.month, start.day + i),
      ];
    case ReportPeriod.month:
      final count = DateTime(day.year, day.month + 1, 0).day;
      return [
        for (var i = 1; i <= count; i++) DateTime(day.year, day.month, i),
      ];
  }
}

/// The days a period's chart draws: a lone day is shown with the six before
/// it, so it reads against its own week.
List<DateTime> chartDaysOf(ReportPeriod period, DateTime anchor) {
  if (period != ReportPeriod.day) return daysOf(period, anchor);
  final day = dateOnly(anchor);
  return [
    for (var i = 6; i >= 0; i--) DateTime(day.year, day.month, day.day - i),
  ];
}

/// [anchor] moved one [period] back (`step` -1) or forward (+1).
DateTime shiftPeriod(ReportPeriod period, DateTime anchor, int step) {
  final d = dateOnly(anchor);
  return switch (period) {
    ReportPeriod.day => DateTime(d.year, d.month, d.day + step),
    ReportPeriod.week => DateTime(d.year, d.month, d.day + 7 * step),
    ReportPeriod.month => DateTime(d.year, d.month + step),
  };
}

/// What each Mushaf page holds — its ayah count, the surahs on it, its
/// juz' — worked out once from the Quran metadata.
class QuranPageFacts {
  final List<int> _ayahs;
  final List<List<int>> _surahs;
  final List<int> _juz;
  final List<Surah> surahs;

  QuranPageFacts._(this._ayahs, this._surahs, this._juz, this.surahs);

  factory QuranPageFacts.from(List<QuranPage> pages, List<Surah> surahs) {
    final ordered = [...pages]
      ..sort((a, b) => a.pageNumber.compareTo(b.pageNumber));
    final bySurah = {for (final s in surahs) s.number: s};
    // Ayah positions counted from the start of the Mushaf.
    final before = <int, int>{};
    var running = 0;
    for (var n = 1; n <= 114; n++) {
      before[n] = running;
      running += bySurah[n]?.ayahCount ?? 0;
    }
    final total = running;
    int indexOf(int surah, int ayah) => (before[surah] ?? 0) + ayah - 1;

    final ayahs = List<int>.filled(Mushaf.lastPage + 1, 0);
    final onPage = List<List<int>>.generate(
      Mushaf.lastPage + 1,
      (_) => const [],
    );
    final juz = List<int>.filled(Mushaf.lastPage + 1, 0);
    for (var i = 0; i < ordered.length; i++) {
      final page = ordered[i];
      final n = page.pageNumber;
      if (n < Mushaf.firstPage || n > Mushaf.lastPage) continue;
      final start = indexOf(page.startSurahId, page.startAyahNumber);
      final next = i + 1 < ordered.length
          ? indexOf(ordered[i + 1].startSurahId, ordered[i + 1].startAyahNumber)
          : total;
      ayahs[n] = (next - start).clamp(0, total);
      // The last surah on the page is the one its final ayah is in.
      var lastSurah = page.startSurahId;
      while (lastSurah < 114 && (before[lastSurah + 1] ?? total) < next) {
        lastSurah++;
      }
      onPage[n] = [for (var s = page.startSurahId; s <= lastSurah; s++) s];
      juz[n] = page.juzNumber;
    }
    return QuranPageFacts._(ayahs, onPage, juz, surahs);
  }

  int ayahsOn(int page) => _valid(page) ? _ayahs[page] : 0;
  List<int> surahsOn(int page) => _valid(page) ? _surahs[page] : const [];
  int juzOf(int page) => _valid(page) ? _juz[page] : 0;

  bool _valid(int page) => page >= Mushaf.firstPage && page <= Mushaf.lastPage;

  /// Pages surah [number] spans.
  Set<int> pagesOfSurah(int number) => {
    for (var p = Mushaf.firstPage; p <= Mushaf.lastPage; p++)
      if (_surahs[p].contains(number)) p,
  };
}

/// One Tasbih day, summed over every dhikr.
class TasbihDayTotal {
  final int taps;
  final int completions;
  const TasbihDayTotal(this.taps, this.completions);
}

/// Everything the Activity Report shows, computed from the recorded log —
/// never anything estimated or invented. Built fresh on each rebuild of the
/// report; every query is a sum over a handful of days.
class ActivityReport {
  final Map<String, ActivityDay> days;

  /// Tasbih's own log: dhikr id → day key → entry.
  final Map<String, Map<String, TasbihDayEntry>> tasbihLog;
  final QuranPageFacts? quran;
  final KhatmaProgress khatma;

  /// The Morning and Evening lists, when the catalog holds them.
  final AdkarCategory? morning;
  final AdkarCategory? evening;
  final DateTime today;

  late final Map<String, TasbihDayTotal> _tasbihByDay = () {
    final out = <String, TasbihDayTotal>{};
    for (final byDay in tasbihLog.values) {
      for (final e in byDay.entries) {
        final prev = out[e.key];
        out[e.key] = TasbihDayTotal(
          (prev?.taps ?? 0) + e.value.taps,
          (prev?.completions ?? 0) + e.value.completions,
        );
      }
    }
    return out;
  }();

  ActivityReport({
    required this.days,
    required this.tasbihLog,
    required this.khatma,
    required DateTime today,
    this.quran,
    this.morning,
    this.evening,
  }) : today = dateOnly(today);

  ActivityDay? dayOf(DateTime d) => days[activityDayKey(d)];

  // ── Per-day measures ────────────────────────────────────────────────

  int pagesOn(DateTime d) => dayOf(d)?.quranPages.length ?? 0;

  int ayahsOn(DateTime d) {
    final facts = quran;
    final pages = dayOf(d)?.quranPages;
    if (facts == null || pages == null) return 0;
    return pages.fold(0, (sum, p) => sum + facts.ayahsOn(p));
  }

  int hadithOn(DateTime d) => dayOf(d)?.hadithCount ?? 0;

  int adkarTapsOn(DateTime d) => dayOf(d)?.adkarTapCount ?? 0;

  int tasbihTapsOn(DateTime d) => _tasbihByDay[activityDayKey(d)]?.taps ?? 0;

  int tasbihCompletionsOn(DateTime d) =>
      _tasbihByDay[activityDayKey(d)]?.completions ?? 0;

  /// [category]'s reps said on [d], toward its full target, 0..1.
  double categoryProgressOn(AdkarCategory category, DateTime d) {
    final taps = dayOf(d)?.adkarTaps[category.id] ?? const <int, int>{};
    var said = 0;
    var needed = 0;
    for (final item in category.items) {
      final target = item.count ?? 1;
      needed += target;
      said += (taps[item.id] ?? 0).clamp(0, target);
    }
    if (dayOf(d)?.adkarCompleted.contains(category.id) ?? false) return 1;
    return needed == 0 ? 0 : said / needed;
  }

  bool categoryDoneOn(AdkarCategory category, DateTime d) =>
      categoryProgressOn(category, d) >= 1;

  bool morningDoneOn(DateTime d) =>
      morning != null && categoryDoneOn(morning!, d);
  bool eveningDoneOn(DateTime d) =>
      evening != null && categoryDoneOn(evening!, d);

  /// Duas finished on [d], the Morning/Evening lists included.
  int adkarCompletionsOn(DateTime d) => dayOf(d)?.adkarCompleted.length ?? 0;

  bool quranActiveOn(DateTime d) => pagesOn(d) > 0;
  bool hadithActiveOn(DateTime d) => hadithOn(d) > 0;
  bool adkarActiveOn(DateTime d) => adkarTapsOn(d) > 0;
  bool tasbihActiveOn(DateTime d) => tasbihTapsOn(d) > 0;
  bool routinesActiveOn(DateTime d) => morningDoneOn(d) || eveningDoneOn(d);

  /// How many of the four kinds of activity were done on [d], 0..4.
  int featuresOn(DateTime d) =>
      (quranActiveOn(d) ? 1 : 0) +
      (hadithActiveOn(d) ? 1 : 0) +
      (adkarActiveOn(d) ? 1 : 0) +
      (tasbihActiveOn(d) ? 1 : 0);

  bool activeOn(DateTime d) => featuresOn(d) > 0;

  // ── Over a span ─────────────────────────────────────────────────────

  int sum(List<DateTime> span, int Function(DateTime) measure) =>
      span.fold(0, (s, d) => s + measure(d));

  int count(List<DateTime> span, bool Function(DateTime) test) =>
      span.where(test).length;

  /// The span with any future days dropped — what "out of how many days"
  /// is counted against.
  List<DateTime> elapsed(List<DateTime> span) =>
      span.where((d) => !d.isAfter(today)).toList();

  /// Distinct surahs touched on the pages read in [span].
  Set<int> surahsIn(List<DateTime> span) {
    final facts = quran;
    if (facts == null) return {};
    return {
      for (final d in span)
        for (final p in dayOf(d)?.quranPages ?? const <int>{})
          ...facts.surahsOn(p),
    };
  }

  Set<int> juzIn(List<DateTime> span) {
    final facts = quran;
    if (facts == null) return {};
    return {
      for (final d in span)
        for (final p in dayOf(d)?.quranPages ?? const <int>{}) facts.juzOf(p),
    }..remove(0);
  }

  /// Surah → pages of it read in [span], most read first.
  List<MapEntry<int, int>> topSurahs(List<DateTime> span, {int limit = 5}) {
    final facts = quran;
    if (facts == null) return const [];
    final counts = <int, int>{};
    for (final d in span) {
      for (final p in dayOf(d)?.quranPages ?? const <int>{}) {
        for (final s in facts.surahsOn(p)) {
          counts[s] = (counts[s] ?? 0) + 1;
        }
      }
    }
    final list = counts.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    return list.take(limit).toList();
  }

  /// Book id → hadith read in [span].
  Map<int, int> hadithByBook(List<DateTime> span) {
    final out = <int, int>{};
    for (final d in span) {
      for (final e in dayOf(d)?.hadiths.entries ?? const <MapEntry<int, Set<String>>>[]) {
        out[e.key] = (out[e.key] ?? 0) + e.value.length;
      }
    }
    return out;
  }

  /// Category id → taps in [span].
  Map<int, int> adkarByCategory(List<DateTime> span) {
    final out = <int, int>{};
    for (final d in span) {
      final day = dayOf(d);
      if (day == null) continue;
      for (final id in day.adkarTaps.keys) {
        out[id] = (out[id] ?? 0) + day.tapsIn(id);
      }
    }
    return out;
  }

  /// Dhikr id → taps in [span].
  Map<String, int> tasbihByDhikr(List<DateTime> span) {
    final keys = {for (final d in span) activityDayKey(d)};
    final out = <String, int>{};
    for (final e in tasbihLog.entries) {
      var taps = 0;
      for (final day in e.value.entries) {
        if (keys.contains(day.key)) taps += day.value.taps;
      }
      if (taps > 0) out[e.key] = taps;
    }
    return out;
  }

  // ── Streaks ─────────────────────────────────────────────────────────

  /// Consecutive days up to today on which [test] held. A streak whose
  /// today isn't done yet is still alive, counted up to yesterday.
  int currentStreak(bool Function(DateTime) test) {
    var d = test(today)
        ? today
        : DateTime(today.year, today.month, today.day - 1);
    var n = 0;
    while (test(d)) {
      n++;
      d = DateTime(d.year, d.month, d.day - 1);
    }
    return n;
  }

  /// The longest run of days on which [test] held, over everything
  /// recorded.
  int bestStreak(bool Function(DateTime) test) {
    final first = firstRecordedDay;
    if (first == null) return 0;
    var best = 0;
    var run = 0;
    for (var d = first;
        !d.isAfter(today);
        d = DateTime(d.year, d.month, d.day + 1)) {
      if (test(d)) {
        run++;
        if (run > best) best = run;
      } else {
        run = 0;
      }
    }
    return best;
  }

  DateTime? get firstRecordedDay {
    DateTime? first;
    for (final key in [...days.keys, ..._tasbihByDay.keys]) {
      final d = parseActivityDayKey(key);
      if (d != null && (first == null || d.isBefore(first))) first = d;
    }
    return first;
  }

  // ── Lifetime ────────────────────────────────────────────────────────

  int get lifetimePages =>
      days.values.fold(0, (s, d) => s + d.quranPages.length);
  int get lifetimeHadith => days.values.fold(0, (s, d) => s + d.hadithCount);
  int get lifetimeAdkarTaps =>
      days.values.fold(0, (s, d) => s + d.adkarTapCount);
  int get lifetimeTasbih =>
      _tasbihByDay.values.fold(0, (s, d) => s + d.taps);
  int get activeDaysEver {
    final keys = <String>{
      for (final e in days.entries)
        if (!e.value.isEmpty) e.key,
      for (final e in _tasbihByDay.entries)
        if (e.value.taps > 0) e.key,
    };
    return keys.length;
  }

  // ── Khatma ──────────────────────────────────────────────────────────

  double get khatmaFraction => khatma.pages.length / Mushaf.pageCount;

  /// Pages a day since the Khatma began, or null before it has.
  double? get khatmaPace {
    final started = khatma.started;
    if (started == null || khatma.pages.isEmpty) return null;
    final days = today.difference(started).inDays + 1;
    return khatma.pages.length / days;
  }

  /// When the Khatma will be finished at [khatmaPace], or null.
  DateTime? get khatmaForecast {
    final pace = khatmaPace;
    if (pace == null || pace <= 0) return null;
    final left = Mushaf.pageCount - khatma.pages.length;
    return DateTime(today.year, today.month, today.day + (left / pace).ceil());
  }

  /// Juz' number → share of its pages read in the current Khatma.
  Map<int, double> khatmaByJuz() {
    final facts = quran;
    if (facts == null) return {};
    final total = <int, int>{};
    final read = <int, int>{};
    for (var p = Mushaf.firstPage; p <= Mushaf.lastPage; p++) {
      final j = facts.juzOf(p);
      if (j == 0) continue;
      total[j] = (total[j] ?? 0) + 1;
      if (khatma.pages.contains(p)) read[j] = (read[j] ?? 0) + 1;
    }
    return {for (final e in total.entries) e.key: (read[e.key] ?? 0) / e.value};
  }

  /// Surahs every page of which has been read in the current Khatma.
  int get khatmaSurahsDone {
    final facts = quran;
    if (facts == null) return 0;
    var n = 0;
    for (var s = 1; s <= 114; s++) {
      final pages = facts.pagesOfSurah(s);
      if (pages.isNotEmpty && khatma.pages.containsAll(pages)) n++;
    }
    return n;
  }

  // ── Achievements ────────────────────────────────────────────────────

  List<Achievement> get achievements {
    final best = bestStreak(activeOn);
    final routines = bestStreak((d) => morningDoneOn(d) && eveningDoneOn(d));
    return [
      Achievement(AchievementKind.firstPage, lifetimePages, 1),
      Achievement(AchievementKind.pages100, lifetimePages, 100),
      Achievement(AchievementKind.firstKhatma, khatma.completed.length, 1),
      Achievement(AchievementKind.streak7, best, 7),
      Achievement(AchievementKind.streak30, best, 30),
      Achievement(AchievementKind.routines7, routines, 7),
      Achievement(AchievementKind.hadith100, lifetimeHadith, 100),
      Achievement(AchievementKind.tasbih1000, lifetimeTasbih, 1000),
    ];
  }
}

enum AchievementKind {
  firstPage,
  pages100,
  firstKhatma,
  streak7,
  streak30,
  routines7,
  hadith100,
  tasbih1000,
}

class Achievement {
  final AchievementKind kind;
  final int value;
  final int goal;

  const Achievement(this.kind, this.value, this.goal);

  bool get earned => value >= goal;
  double get fraction => goal == 0 ? 1 : (value / goal).clamp(0, 1).toDouble();
}
