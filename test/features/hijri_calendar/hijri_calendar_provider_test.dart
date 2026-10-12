import 'package:flutter_test/flutter_test.dart';
import 'package:quran_app/features/hijri_calendar/domain/calendar_note_repository.dart';
import 'package:quran_app/features/hijri_calendar/domain/hijri_date.dart';
import 'package:quran_app/features/hijri_calendar/presentation/hijri_calendar_provider.dart';

class _FakeCalendarNoteRepository implements CalendarNoteRepository {
  final Map<String, String> _notes = {};

  @override
  Map<String, String> getNotes() => Map.of(_notes);

  @override
  Future<void> setNote(String dateKey, String note) async {
    if (note.trim().isEmpty) {
      _notes.remove(dateKey);
    } else {
      _notes[dateKey] = note;
    }
  }

  @override
  Future<void> removeNote(String dateKey) async {
    _notes.remove(dateKey);
  }
}

void main() {
  const today = HijriDate(year: 1445, month: 9, day: 15);

  late _FakeCalendarNoteRepository repository;
  late HijriCalendarProvider provider;

  setUp(() {
    repository = _FakeCalendarNoteRepository();
    provider = HijriCalendarProvider(repository, today: today);
  });

  test('opens on the current month with today selected', () {
    expect(provider.displayedMonth, today);
    expect(provider.selectedDate, today);
  });

  test('goToNextMonth advances the displayed month by one', () {
    provider.goToNextMonth();
    expect(provider.displayedMonth, today.addMonths(1));
  });

  test('goToPreviousMonth steps back one month, crossing a year boundary', () {
    final provider2 = HijriCalendarProvider(
      repository,
      today: const HijriDate(year: 1446, month: 1, day: 3),
    );
    provider2.goToPreviousMonth();
    expect(
      provider2.displayedMonth,
      const HijriDate(year: 1445, month: 12, day: 3),
    );
  });

  test(
    'goToToday resets the displayed month and selection after navigating away',
    () {
      provider.goToNextMonth();
      provider.goToNextMonth();
      provider.selectDate(provider.displayedMonth);
      provider.goToToday();
      expect(provider.displayedMonth, today);
      expect(provider.selectedDate, today);
    },
  );

  test(
    'selectDate jumps the displayed month when selecting a day outside it',
    () {
      final farDate = today.addMonths(3);
      provider.selectDate(farDate);
      expect(provider.selectedDate, farDate);
      expect(provider.displayedMonth, farDate);
    },
  );

  test('saveNote is reflected immediately by noteFor', () async {
    expect(provider.noteFor(today), isNull);
    await provider.saveNote(today, 'Fast today');
    expect(provider.noteFor(today), 'Fast today');
  });

  test('saveNote with blank text clears the note', () async {
    await provider.saveNote(today, 'Remember this');
    await provider.saveNote(today, '   ');
    expect(provider.noteFor(today), isNull);
  });

  test('notifies listeners on navigation and selection changes', () {
    var notifications = 0;
    provider.addListener(() => notifications++);
    provider.goToNextMonth();
    provider.selectDate(today);
    expect(notifications, 2);
  });
}
