import 'package:flutter_test/flutter_test.dart';
import 'package:quran_app/features/hijri_calendar/domain/hijri_date.dart';
import 'package:quran_app/features/hijri_calendar/domain/islamic_event.dart';

void main() {
  group('IslamicEventsCatalog.forYear', () {
    test('resolves every catalog entry for the given Hijri year', () {
      final resolved = IslamicEventsCatalog.forYear(1445);
      expect(resolved.length, IslamicEventsCatalog.all.length);
      for (final event in resolved) {
        expect(event.date.year, 1445);
      }
    });

    test('is sorted in Hijri calendar order', () {
      final resolved = IslamicEventsCatalog.forYear(1445);
      for (var i = 1; i < resolved.length; i++) {
        expect(resolved[i - 1].date <= resolved[i].date, isTrue);
      }
    });
  });

  group('IslamicEventsCatalog.onDate', () {
    test('finds Eid al-Fitr on the 1st of Shawwal', () {
      final events = IslamicEventsCatalog.onDate(
        const HijriDate(year: 1445, month: 10, day: 1),
      );
      expect(events.map((e) => e.event.id), contains('eid_al_fitr'));
    });

    test('finds a range event (Hajj season) on any day within its range', () {
      expect(
        IslamicEventsCatalog.onDate(
          const HijriDate(year: 1445, month: 12, day: 10),
        ).map((e) => e.event.id),
        contains('hajj_season'),
      );
      expect(
        IslamicEventsCatalog.onDate(
          const HijriDate(year: 1445, month: 12, day: 7),
        ).map((e) => e.event.id),
        isNot(contains('hajj_season')),
      );
    });

    test('returns nothing for an ordinary day', () {
      expect(
        IslamicEventsCatalog.onDate(
          const HijriDate(year: 1445, month: 5, day: 15),
        ),
        isEmpty,
      );
    });
  });

  group('IslamicEventsCatalog.upcoming', () {
    test(
      'returns events in chronological order starting on or after "from"',
      () {
        final from = const HijriDate(year: 1445, month: 9, day: 15);
        final upcoming = IslamicEventsCatalog.upcoming(from, count: 3);
        expect(upcoming.length, 3);
        expect(upcoming.first.event.id, 'laylat_al_qadr');
        for (var i = 1; i < upcoming.length; i++) {
          expect(upcoming[i - 1].date <= upcoming[i].date, isTrue);
        }
      },
    );

    test('spills into the next Hijri year near year-end', () {
      final from = const HijriDate(year: 1445, month: 12, day: 15);
      final upcoming = IslamicEventsCatalog.upcoming(from, count: 2);
      expect(upcoming.first.event.id, 'islamic_new_year');
      expect(upcoming.first.date.year, 1446);
    });
  });
}
