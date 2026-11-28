import 'package:flutter_test/flutter_test.dart';
import 'package:quran_app/features/prayer_times/domain/prayer_times_calculator.dart';

/// Minutes since UTC midnight, so the test doesn't depend on the machine's
/// own time zone.
int _utcMinutes(DateTime t) {
  final u = t.toUtc();
  return u.hour * 60 + u.minute;
}

int _hm(int h, int m) => h * 60 + m;

void main() {
  group('PrayerTimesCalculator', () {
    test('Makkah, 1 Jan 2024, Umm al-Qura matches the published table', () {
      final day = PrayerTimesCalculator.forDate(
        date: DateTime(2024),
        latitude: 21.4225,
        longitude: 39.8262,
        method: CalculationMethod.ummAlQura,
      );
      // Published (AST, UTC+3): Fajr 05:38, Sunrise 06:58, Dhuhr 12:23,
      // Asr 15:27, Maghrib 17:47, Isha 19:17.
      final expected = {
        Prayer.fajr: _hm(2, 38),
        Prayer.sunrise: _hm(3, 58),
        Prayer.dhuhr: _hm(9, 23),
        Prayer.asr: _hm(12, 27),
        Prayer.maghrib: _hm(14, 47),
        Prayer.isha: _hm(16, 17),
      };
      for (final entry in expected.entries) {
        expect(
          (_utcMinutes(day[entry.key]) - entry.value).abs(),
          lessThanOrEqualTo(3),
          reason: '${entry.key} was ${day[entry.key].toUtc()}',
        );
      }
    });

    test('times come in order and Isha is Maghrib + 90 for Umm al-Qura', () {
      final day = PrayerTimesCalculator.forDate(
        date: DateTime(2025, 6, 15),
        latitude: 2.0469,
        longitude: 45.3182,
        method: CalculationMethod.ummAlQura,
      );
      final ordered = Prayer.values.map((p) => day[p]).toList();
      for (var i = 1; i < ordered.length; i++) {
        expect(ordered[i].isAfter(ordered[i - 1]), isTrue);
      }
      expect(
        day[Prayer.isha].difference(day[Prayer.maghrib]),
        const Duration(minutes: 90),
      );
    });

    test('Hanafi Asr is later than the standard one', () {
      DateTime asr(AsrMadhab m) => PrayerTimesCalculator.forDate(
        date: DateTime(2025, 3),
        latitude: 24.86,
        longitude: 67.0,
        method: CalculationMethod.karachi,
        madhab: m,
      )[Prayer.asr];
      expect(asr(AsrMadhab.hanafi).isAfter(asr(AsrMadhab.standard)), isTrue);
    });

    test('high latitude summer still yields Fajr and Isha', () {
      final day = PrayerTimesCalculator.forDate(
        date: DateTime(2025, 6, 21),
        latitude: 59.33,
        longitude: 18.06,
      );
      expect(day[Prayer.fajr].isBefore(day[Prayer.sunrise]), isTrue);
      expect(day[Prayer.isha].isAfter(day[Prayer.maghrib]), isTrue);
    });
  });
}
