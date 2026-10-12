import 'hijri_date.dart';

/// A named Islamic occasion anchored to a fixed Hijri month/day, resolved to
/// a concrete [HijriDate]/Gregorian pair for one particular year.
///
/// Every occasion here is a *calculated* date, in the same sense as
/// [HijriDate] itself — see that class's doc comment. Laylat al-Qadr in
/// particular has no fixed date in any convention; the 27th of Ramadan is
/// only the most commonly observed of the last ten nights' odd nights, and
/// is presented as such rather than as the confirmed night.
class IslamicEvent {
  final String id;
  final String name;
  final String nameArabic;
  final String description;
  final int hijriMonth;
  final int hijriDay;

  /// True for occasions spanning a known range (e.g. Hajj season) — the
  /// resolved date marks the start of that range, and [rangeEndDay] the end,
  /// within the same [hijriMonth].
  final int? rangeEndDay;

  const IslamicEvent({
    required this.id,
    required this.name,
    required this.nameArabic,
    required this.description,
    required this.hijriMonth,
    required this.hijriDay,
    this.rangeEndDay,
  });

  /// This occasion resolved against a specific Hijri [year].
  ResolvedIslamicEvent resolve(int year) {
    final start = HijriDate(year: year, month: hijriMonth, day: hijriDay);
    final end = rangeEndDay == null
        ? null
        : HijriDate(year: year, month: hijriMonth, day: rangeEndDay!);
    return ResolvedIslamicEvent(event: this, date: start, rangeEnd: end);
  }
}

/// [IslamicEvent] resolved to one occurrence, with its Hijri and (derived)
/// Gregorian dates.
class ResolvedIslamicEvent {
  final IslamicEvent event;
  final HijriDate date;
  final HijriDate? rangeEnd;

  ResolvedIslamicEvent({
    required this.event,
    required this.date,
    this.rangeEnd,
  });

  DateTime get gregorianDate => date.toGregorian();
  DateTime? get gregorianRangeEnd => rangeEnd?.toGregorian();

  bool fallsOn(HijriDate day) {
    if (rangeEnd == null) return date.isSameDay(day);
    return day >= date && day <= rangeEnd!;
  }
}

/// The catalog of recurring Islamic occasions and lookups against it.
class IslamicEventsCatalog {
  const IslamicEventsCatalog._();

  static const List<IslamicEvent> all = [
    IslamicEvent(
      id: 'islamic_new_year',
      name: 'Islamic New Year',
      nameArabic: 'رأس السنة الهجرية',
      description: 'The first day of Muharram, the start of the Hijri year.',
      hijriMonth: 1,
      hijriDay: 1,
    ),
    IslamicEvent(
      id: 'ashura',
      name: 'Ashura',
      nameArabic: 'عاشوراء',
      description: 'The 10th of Muharram, observed with fasting.',
      hijriMonth: 1,
      hijriDay: 10,
    ),
    IslamicEvent(
      id: 'mawlid',
      name: 'Mawlid al-Nabi',
      nameArabic: 'المولد النبوي',
      description: "The traditional date for the Prophet's ﷺ birth.",
      hijriMonth: 3,
      hijriDay: 12,
    ),
    IslamicEvent(
      id: 'ramadan_start',
      name: 'Start of Ramadan',
      nameArabic: 'بداية رمضان',
      description: 'The first day of the fasting month.',
      hijriMonth: 9,
      hijriDay: 1,
    ),
    IslamicEvent(
      id: 'laylat_al_qadr',
      name: 'Laylat al-Qadr (commonly observed)',
      nameArabic: 'ليلة القدر',
      description:
          'The Night of Decree — most commonly observed on the 27th of Ramadan, '
          'though it falls on one of the last ten odd nights and is not fixed '
          'to any single date.',
      hijriMonth: 9,
      hijriDay: 27,
    ),
    IslamicEvent(
      id: 'eid_al_fitr',
      name: 'Eid al-Fitr',
      nameArabic: 'عيد الفطر',
      description: 'The festival marking the end of Ramadan.',
      hijriMonth: 10,
      hijriDay: 1,
    ),
    IslamicEvent(
      id: 'hajj_season',
      name: 'Hajj Season',
      nameArabic: 'موسم الحج',
      description: 'The days of the Hajj pilgrimage rites.',
      hijriMonth: 12,
      hijriDay: 8,
      rangeEndDay: 13,
    ),
    IslamicEvent(
      id: 'day_of_arafah',
      name: 'Day of Arafah',
      nameArabic: 'يوم عرفة',
      description: "The 9th of Dhu al-Hijjah, the day of Hajj's central rite.",
      hijriMonth: 12,
      hijriDay: 9,
    ),
    IslamicEvent(
      id: 'eid_al_adha',
      name: 'Eid al-Adha',
      nameArabic: 'عيد الأضحى',
      description: 'The festival of sacrifice, on the 10th of Dhu al-Hijjah.',
      hijriMonth: 12,
      hijriDay: 10,
    ),
  ];

  /// Every occasion resolved against [year], in Hijri calendar order.
  static List<ResolvedIslamicEvent> forYear(int year) {
    final resolved = all.map((event) => event.resolve(year)).toList()
      ..sort((a, b) => a.date.compareTo(b.date));
    return resolved;
  }

  /// Occasions that fall on [date] (single-day or within a range event).
  static List<ResolvedIslamicEvent> onDate(HijriDate date) {
    return forYear(date.year).where((event) => event.fallsOn(date)).toList();
  }

  /// Whether [date] carries at least one occasion — what the calendar grid
  /// uses to decide whether to paint an event dot on a day cell.
  static bool hasEvent(HijriDate date) => onDate(date).isNotEmpty;

  /// The next [count] occasions on or after [from], resolved across [from]'s
  /// year and the following year so the list never runs dry near year-end.
  static List<ResolvedIslamicEvent> upcoming(HijriDate from, {int count = 5}) {
    final candidates =
        [
            ...forYear(from.year),
            ...forYear(from.year + 1),
          ].where((event) => (event.rangeEnd ?? event.date) >= from).toList()
          ..sort((a, b) => a.date.compareTo(b.date));
    return candidates.take(count).toList();
  }
}
