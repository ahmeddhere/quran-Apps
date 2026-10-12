import 'package:flutter_test/flutter_test.dart';
import 'package:quran_app/features/hijri_calendar/domain/hijri_date.dart';

void main() {
  group('Gregorian <-> Hijri round trip', () {
    test('converts a known Ramadan date correctly', () {
      final hijri = HijriDate.fromGregorian(DateTime(2024, 3, 11));
      expect(hijri.year, 1445);
      expect(hijri.month, 9);
      expect(hijri.day, 1);
    });

    test('round-trips through Gregorian and back for a wide date range', () {
      for (
        var date = DateTime(1950);
        date.isBefore(DateTime(2100));
        date = date.add(const Duration(days: 37))
      ) {
        final hijri = HijriDate.fromGregorian(date);
        final back = hijri.toGregorian();
        expect(
          back,
          DateTime(date.year, date.month, date.day),
          reason: 'failed for $date',
        );
      }
    });

    test('epoch of the Hijri calendar matches 622 CE', () {
      final epoch = const HijriDate(year: 1, month: 1, day: 1).toGregorian();
      expect(epoch, DateTime(622, 7, 19));
    });
  });

  group('leap years', () {
    test('11 leap years occur in every 30-year cycle', () {
      var leapCount = 0;
      for (var year = 1; year <= 30; year++) {
        if (HijriDate.isLeapYear(year)) leapCount++;
      }
      expect(leapCount, 11);
    });

    test('leap year adds a 30th day to Dhu al-Hijjah', () {
      // Year 2 of the tabular cycle is a known leap year.
      expect(HijriDate.isLeapYear(2), isTrue);
      expect(HijriDate.daysInMonth(2, 12), 30);
      expect(HijriDate.isLeapYear(1), isFalse);
      expect(HijriDate.daysInMonth(1, 12), 29);
    });

    test('Umm al-Qura months are 29 or 30 days', () {
      for (var month = 1; month <= 12; month++) {
        expect(HijriDate.daysInMonth(1445, month), anyOf(29, 30));
      }
    });

    test('matches the Umm al-Qura calendar for 3 Oct 2026', () {
      final hijri = HijriDate.fromGregorian(DateTime(2026, 10, 3));
      expect([hijri.year, hijri.month, hijri.day], [1448, 4, 22]);
    });
  });

  group('month arithmetic and boundaries', () {
    test('addMonths rolls over into the next year at month 12', () {
      const date = HijriDate(year: 1445, month: 12, day: 5);
      final next = date.addMonths(1);
      expect(next.year, 1446);
      expect(next.month, 1);
      expect(next.day, 5);
    });

    test('addMonths rolls backward across a year boundary', () {
      const date = HijriDate(year: 1446, month: 1, day: 5);
      final prev = date.addMonths(-1);
      expect(prev.year, 1445);
      expect(prev.month, 12);
      expect(prev.day, 5);
    });

    test('addMonths clamps the day when the target month is shorter', () {
      const date = HijriDate(year: 1445, month: 2, day: 30);
      final next = date.addMonths(-1);
      expect(next.month, 1);
      expect(next.day, 29);
    });
  });

  group('comparisons and equality', () {
    test('compareTo orders chronologically', () {
      const a = HijriDate(year: 1445, month: 1, day: 1);
      const b = HijriDate(year: 1445, month: 1, day: 2);
      expect(a < b, isTrue);
      expect(b > a, isTrue);
    });

    test('equal dates compare equal', () {
      const a = HijriDate(year: 1445, month: 9, day: 1);
      const b = HijriDate(year: 1445, month: 9, day: 1);
      expect(a, b);
      expect(a.isSameDay(b), isTrue);
    });
  });

  group('weekday', () {
    test('weekday matches DateTime.weekday minus one (Monday-based)', () {
      final hijri = HijriDate.fromGregorian(DateTime(2024, 3, 11));
      expect(hijri.weekday, DateTime(2024, 3, 11).weekday - 1);
    });
  });
}
