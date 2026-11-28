/// How often a dhikr's progress starts over on its own. [none] is the
/// original behaviour — the count only clears when the reader resets it.
enum TasbihPeriod {
  none,
  daily,
  weekly,
  monthly;

  /// The week the weekly reset counts in starts on Saturday, as it does in
  /// Somalia and most of the Arab world (so it ends after Friday).
  static const int weekStartsOn = DateTime.saturday;

  static TasbihPeriod fromName(String? name) {
    for (final p in values) {
      if (p.name == name) return p;
    }
    return none;
  }

  /// The first day of the period [moment] falls in, at midnight local time,
  /// or null for [none] (which never rolls over).
  DateTime? startOf(DateTime moment) {
    final day = dateOnly(moment);
    switch (this) {
      case none:
        return null;
      case daily:
        return day;
      case weekly:
        return startOfWeek(day);
      case monthly:
        return DateTime(day.year, day.month);
    }
  }

  /// The first day of the next period, i.e. the moment this one resets.
  DateTime? nextStartAfter(DateTime moment) {
    final start = startOf(moment);
    if (start == null) return null;
    switch (this) {
      case none:
        return null;
      case daily:
        return DateTime(start.year, start.month, start.day + 1);
      case weekly:
        return DateTime(start.year, start.month, start.day + 7);
      case monthly:
        return DateTime(start.year, start.month + 1);
    }
  }

  static DateTime dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

  static DateTime startOfWeek(DateTime d) {
    final day = dateOnly(d);
    final back = (day.weekday - weekStartsOn) % 7;
    return DateTime(day.year, day.month, day.day - back);
  }
}

/// One day's activity on one dhikr: taps counted and targets completed.
class TasbihDayEntry {
  final int taps;
  final int completions;

  const TasbihDayEntry({this.taps = 0, this.completions = 0});

  TasbihDayEntry operator +(TasbihDayEntry other) => TasbihDayEntry(
    taps: taps + other.taps,
    completions: completions + other.completions,
  );

  bool get isEmpty => taps <= 0 && completions <= 0;

  Map<String, Object?> toJson() => {'t': taps, 'c': completions};

  factory TasbihDayEntry.fromJson(Map<String, Object?> json) => TasbihDayEntry(
    taps: (json['t'] as num?)?.toInt() ?? 0,
    completions: (json['c'] as num?)?.toInt() ?? 0,
  );
}

/// `yyyy-MM-dd` for a local date — the daily log's key.
String tasbihDayKey(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-'
    '${d.month.toString().padLeft(2, '0')}-'
    '${d.day.toString().padLeft(2, '0')}';
