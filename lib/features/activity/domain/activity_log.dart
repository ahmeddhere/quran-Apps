/// What the reader actually did on one local calendar day, across the
/// features that don't keep a dated log of their own. Tasbih already keeps
/// one (see `TasbihRepository.getDailyLog`), so it is read from there rather
/// than copied here.
///
/// Everything is recorded at the moment it happens — see `ActivityProvider`
/// — so a report is only ever a sum over these days, never an estimate.
class ActivityDay {
  /// Mushaf pages the reader stayed on long enough to have read them.
  final Set<int> quranPages;

  /// Hadith read, by book id → the hadith's stable key (or row id).
  final Map<int, Set<String>> hadiths;

  /// Adkar taps, by category id → dhikr id → taps that day. The Morning and
  /// Evening lists are the negative ids `AdhkarRoutine.categoryId` gives.
  final Map<int, Map<int, int>> adkarTaps;

  /// Categories whose every dhikr reached its target that day.
  final Set<int> adkarCompleted;

  ActivityDay({
    Set<int>? quranPages,
    Map<int, Set<String>>? hadiths,
    Map<int, Map<int, int>>? adkarTaps,
    Set<int>? adkarCompleted,
  }) : quranPages = quranPages ?? <int>{},
       hadiths = hadiths ?? <int, Set<String>>{},
       adkarTaps = adkarTaps ?? <int, Map<int, int>>{},
       adkarCompleted = adkarCompleted ?? <int>{};

  int get hadithCount =>
      hadiths.values.fold(0, (sum, keys) => sum + keys.length);

  int get adkarTapCount => adkarTaps.values.fold(
    0,
    (sum, byDhikr) => sum + byDhikr.values.fold(0, (s, t) => s + t),
  );

  int tapsIn(int categoryId) =>
      adkarTaps[categoryId]?.values.fold<int>(0, (s, t) => s + t) ?? 0;

  bool get isEmpty =>
      quranPages.isEmpty &&
      hadithCount == 0 &&
      adkarTapCount == 0 &&
      adkarCompleted.isEmpty;

  Map<String, Object?> toJson() => {
    if (quranPages.isNotEmpty) 'q': (quranPages.toList()..sort()),
    if (hadiths.isNotEmpty)
      'h': {
        for (final e in hadiths.entries)
          if (e.value.isNotEmpty) '${e.key}': e.value.toList(),
      },
    if (adkarTaps.isNotEmpty)
      'a': {
        for (final e in adkarTaps.entries)
          '${e.key}': {
            for (final d in e.value.entries)
              if (d.value > 0) '${d.key}': d.value,
          },
      },
    if (adkarCompleted.isNotEmpty) 'd': adkarCompleted.toList(),
  };

  factory ActivityDay.fromJson(Map<String, Object?> json) {
    final pages = <int>{
      for (final p in (json['q'] as List?) ?? const []) (p as num).toInt(),
    };
    final hadiths = <int, Set<String>>{};
    final h = json['h'];
    if (h is Map) {
      for (final e in h.entries) {
        final id = int.tryParse('${e.key}');
        if (id == null || e.value is! List) continue;
        hadiths[id] = {for (final k in e.value as List) '$k'};
      }
    }
    final taps = <int, Map<int, int>>{};
    final a = json['a'];
    if (a is Map) {
      for (final e in a.entries) {
        final id = int.tryParse('${e.key}');
        if (id == null || e.value is! Map) continue;
        final byDhikr = <int, int>{};
        for (final d in (e.value as Map).entries) {
          final dhikr = int.tryParse('${d.key}');
          final n = d.value;
          if (dhikr != null && n is num && n > 0) byDhikr[dhikr] = n.toInt();
        }
        if (byDhikr.isNotEmpty) taps[id] = byDhikr;
      }
    }
    final done = <int>{
      for (final c in (json['d'] as List?) ?? const []) (c as num).toInt(),
    };
    return ActivityDay(
      quranPages: pages,
      hadiths: hadiths,
      adkarTaps: taps,
      adkarCompleted: done,
    );
  }
}

/// One finished pass through the whole Mushaf.
class CompletedKhatma {
  final DateTime started;
  final DateTime finished;

  const CompletedKhatma({required this.started, required this.finished});

  /// Calendar days from the first page to the last, both counted.
  int get days => finished.difference(started).inDays + 1;

  Map<String, Object?> toJson() => {
    's': activityDayKey(started),
    'e': activityDayKey(finished),
  };

  static CompletedKhatma? fromJson(Object? json) {
    if (json is! Map) return null;
    final s = parseActivityDayKey('${json['s']}');
    final e = parseActivityDayKey('${json['e']}');
    if (s == null || e == null) return null;
    return CompletedKhatma(started: s, finished: e);
  }
}

/// The Khatma in progress: which pages of the Mushaf have been read since it
/// began, in any order — a Khatma is every page read once, not a pointer
/// that only moves forward — and every Khatma finished before it.
class KhatmaProgress {
  /// Null until the first page of a Khatma is read.
  final DateTime? started;
  final Set<int> pages;
  final List<CompletedKhatma> completed;

  KhatmaProgress({
    this.started,
    Set<int>? pages,
    List<CompletedKhatma>? completed,
  }) : pages = pages ?? <int>{},
       completed = completed ?? <CompletedKhatma>[];

  Map<String, Object?> toJson() => {
    if (started != null) 's': activityDayKey(started!),
    'p': (pages.toList()..sort()),
    'c': [for (final k in completed) k.toJson()],
  };

  factory KhatmaProgress.fromJson(Map<String, Object?> json) => KhatmaProgress(
    started: parseActivityDayKey('${json['s']}'),
    pages: {
      for (final p in (json['p'] as List?) ?? const []) (p as num).toInt(),
    },
    completed: [
      for (final c in (json['c'] as List?) ?? const [])
        CompletedKhatma.fromJson(c),
    ].whereType<CompletedKhatma>().toList(),
  );
}

/// `yyyy-MM-dd` for a local date — the log's key, the same shape Tasbih's
/// daily log uses so both can be read side by side.
String activityDayKey(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-'
    '${d.month.toString().padLeft(2, '0')}-'
    '${d.day.toString().padLeft(2, '0')}';

DateTime? parseActivityDayKey(String key) {
  final parts = key.split('-');
  if (parts.length != 3) return null;
  final y = int.tryParse(parts[0]);
  final m = int.tryParse(parts[1]);
  final d = int.tryParse(parts[2]);
  if (y == null || m == null || d == null) return null;
  return DateTime(y, m, d);
}
