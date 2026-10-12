import 'umm_al_qura_data.dart';

/// A date on the Islamic calendar, convertible to and from the Gregorian
/// calendar via a Julian Day Number.
///
/// Within 1343-1500 AH this follows the Umm al-Qura calendar (Saudi Arabia's
/// official civil calendar) from a pre-computed month-start table. Outside
/// that range it falls back to the 30-year tabular arithmetic cycle, which
/// can differ from observed months by a day or two. Local moon-sighting
/// committees may still differ from Umm al-Qura by a day, so dates should be
/// presented as calculated, never as an authoritative sighting.
class HijriDate implements Comparable<HijriDate> {
  static const List<String> monthNamesEnglish = [
    'Muharram',
    'Safar',
    "Rabi' al-Awwal",
    "Rabi' al-Thani",
    'Jumada al-Awwal',
    'Jumada al-Thani',
    'Rajab',
    "Sha'ban",
    'Ramadan',
    'Shawwal',
    "Dhu al-Qi'dah",
    'Dhu al-Hijjah',
  ];

  static const List<String> monthNamesArabic = [
    'محرم',
    'صفر',
    'ربيع الأول',
    'ربيع الآخر',
    'جمادى الأولى',
    'جمادى الآخرة',
    'رجب',
    'شعبان',
    'رمضان',
    'شوال',
    'ذو القعدة',
    'ذو الحجة',
  ];

  static const List<String> weekdayNamesEnglish = [
    'Monday',
    'Tuesday',
    'Wednesday',
    'Thursday',
    'Friday',
    'Saturday',
    'Sunday',
  ];

  static const List<String> gregorianMonthNamesEnglish = [
    'January',
    'February',
    'March',
    'April',
    'May',
    'June',
    'July',
    'August',
    'September',
    'October',
    'November',
    'December',
  ];

  static const List<String> weekdayNamesArabic = [
    'الاثنين',
    'الثلاثاء',
    'الأربعاء',
    'الخميس',
    'الجمعة',
    'السبت',
    'الأحد',
  ];

  final int year;
  final int month; // 1-12
  final int day; // 1-30

  const HijriDate({required this.year, required this.month, required this.day});

  factory HijriDate.fromGregorian(DateTime date) {
    final jdn = _gregorianToJdn(date.year, date.month, date.day);
    return _fromJdn(jdn);
  }

  factory HijriDate.now() => HijriDate.fromGregorian(DateTime.now());

  /// Number of days in [month] of [year]. Even months are always 29 days;
  /// odd months are 30, except the last month of a leap year (Dhu al-Hijjah)
  /// which gains a 30th day.
  static int daysInMonth(int year, int month) {
    final index = _tableIndex(year, month);
    if (index != null) {
      return ummAlQuraMonthStartJdn[index + 1] - ummAlQuraMonthStartJdn[index];
    }
    if (month == 12 && isLeapYear(year)) return 30;
    return month.isOdd ? 30 : 29;
  }

  /// Whether [year] is a leap year in the 30-year tabular cycle (11 leap
  /// years per cycle, adding a day to Dhu al-Hijjah).
  static bool isLeapYear(int year) => (11 * year + 14) % 30 < 11;

  DateTime toGregorian() {
    final jdn = _toJdn();
    return _jdnToGregorian(jdn);
  }

  /// Monday-based weekday index, 0 (Monday) through 6 (Sunday) — matching
  /// [DateTime.weekday]'s convention so grid layout math can share it.
  int get weekday => toGregorian().weekday - 1;

  String get monthNameEnglish => monthNamesEnglish[month - 1];
  String get monthNameArabic => monthNamesArabic[month - 1];

  HijriDate copyWith({int? year, int? month, int? day}) => HijriDate(
    year: year ?? this.year,
    month: month ?? this.month,
    day: day ?? this.day,
  );

  /// The same day one month later, clamping the day if the target month is
  /// shorter (e.g. day 30 of a 30-day month rolling into a 29-day month).
  HijriDate addMonths(int delta) {
    final totalMonths = (year * 12 + (month - 1)) + delta;
    final newYear = totalMonths ~/ 12;
    final newMonth = totalMonths % 12 + 1;
    final maxDay = daysInMonth(newYear, newMonth);
    return HijriDate(
      year: newYear,
      month: newMonth,
      day: day > maxDay ? maxDay : day,
    );
  }

  bool isSameDay(HijriDate other) =>
      year == other.year && month == other.month && day == other.day;

  bool isSameMonth(HijriDate other) =>
      year == other.year && month == other.month;

  @override
  int compareTo(HijriDate other) => _toJdn().compareTo(other._toJdn());

  bool operator <(HijriDate other) => compareTo(other) < 0;
  bool operator <=(HijriDate other) => compareTo(other) <= 0;
  bool operator >(HijriDate other) => compareTo(other) > 0;
  bool operator >=(HijriDate other) => compareTo(other) >= 0;

  @override
  bool operator ==(Object other) =>
      other is HijriDate &&
      year == other.year &&
      month == other.month &&
      day == other.day;

  @override
  int get hashCode => Object.hash(year, month, day);

  @override
  String toString() =>
      '${year.toString().padLeft(4, '0')}-${month.toString().padLeft(2, '0')}-${day.toString().padLeft(2, '0')}';

  int _toJdn() => _hijriToJdn(year, month, day);

  /// Index of ([year], [month]) in the Umm al-Qura table, or null if outside it.
  static int? _tableIndex(int year, int month) {
    if (year < ummAlQuraFirstYear || year > ummAlQuraLastYear) return null;
    return (year - ummAlQuraFirstYear) * 12 + (month - 1);
  }

  static HijriDate _fromJdn(int jdn) {
    final table = ummAlQuraMonthStartJdn;
    if (jdn >= table.first && jdn < table.last) {
      var lo = 0;
      var hi = table.length - 2;
      while (lo < hi) {
        final mid = (lo + hi + 1) >> 1;
        if (table[mid] <= jdn) {
          lo = mid;
        } else {
          hi = mid - 1;
        }
      }
      return HijriDate(
        year: ummAlQuraFirstYear + lo ~/ 12,
        month: lo % 12 + 1,
        day: jdn - table[lo] + 1,
      );
    }
    final l = jdn - 1948440 + 10632;
    final n = (l - 1) ~/ 10631;
    final l2 = l - 10631 * n + 354;
    final j =
        ((10985 - l2) ~/ 5316) * ((50 * l2) ~/ 17719) +
        (l2 ~/ 5670) * ((43 * l2) ~/ 15238);
    final l3 =
        l2 -
        ((30 - j) ~/ 15) * ((17719 * j) ~/ 50) -
        (j ~/ 16) * ((15238 * j) ~/ 43) +
        29;
    final month = (24 * l3) ~/ 709;
    final day = l3 - (709 * month) ~/ 24;
    final year = 30 * n + j - 30;
    return HijriDate(year: year, month: month, day: day);
  }

  static int _hijriToJdn(int year, int month, int day) {
    final index = _tableIndex(year, month);
    if (index != null) return ummAlQuraMonthStartJdn[index] + day - 1;
    return ((11 * year + 3) ~/ 30) +
        (354 * year) +
        (30 * month) -
        ((month - 1) ~/ 2) +
        day +
        1948440 -
        385;
  }

  static int _gregorianToJdn(int year, int month, int day) {
    final a = (14 - month) ~/ 12;
    final y = year + 4800 - a;
    final m = month + 12 * a - 3;
    return day +
        ((153 * m + 2) ~/ 5) +
        365 * y +
        (y ~/ 4) -
        (y ~/ 100) +
        (y ~/ 400) -
        32045;
  }

  static DateTime _jdnToGregorian(int jdn) {
    final a = jdn + 32044;
    final b = (4 * a + 3) ~/ 146097;
    final c = a - (146097 * b) ~/ 4;
    final d = (4 * c + 3) ~/ 1461;
    final e = c - (1461 * d) ~/ 4;
    final m = (5 * e + 2) ~/ 153;
    final day = e - (153 * m + 2) ~/ 5 + 1;
    final month = m + 3 - 12 * (m ~/ 10);
    final year = 100 * b + d - 4800 + (m ~/ 10);
    return DateTime(year, month, day);
  }
}
