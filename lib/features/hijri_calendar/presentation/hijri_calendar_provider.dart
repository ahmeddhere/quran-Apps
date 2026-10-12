import 'dart:async';

import 'package:flutter/foundation.dart';

import '../domain/calendar_note_repository.dart';
import '../domain/hijri_date.dart';
import '../domain/islamic_event.dart';

/// Drives the Hijri Calendar screen: which month is on screen, which day is
/// selected, and the reader's own notes attached to specific days. Seeded
/// synchronously from [CalendarNoteRepository] (backed by
/// [SharedPreferences], which reads without awaiting) so the screen opens
/// with real data on its first frame — the same shape as `TasbihProvider`.
class HijriCalendarProvider extends ChangeNotifier {
  final CalendarNoteRepository _repository;

  final HijriDate today;
  late HijriDate _displayedMonth;
  late HijriDate _selectedDate;
  late Map<String, String> _notes;

  HijriCalendarProvider(this._repository, {HijriDate? today})
    : today = today ?? HijriDate.now() {
    _displayedMonth = this.today;
    _selectedDate = this.today;
    _notes = _repository.getNotes();
  }

  HijriDate get displayedMonth => _displayedMonth;
  HijriDate get selectedDate => _selectedDate;

  List<ResolvedIslamicEvent> get eventsInDisplayedMonth =>
      IslamicEventsCatalog.forYear(_displayedMonth.year)
          .where(
            (event) =>
                event.date.isSameMonth(_displayedMonth) ||
                (event.rangeEnd?.isSameMonth(_displayedMonth) ?? false),
          )
          .toList();

  List<ResolvedIslamicEvent> get upcomingEvents =>
      IslamicEventsCatalog.upcoming(today);

  List<ResolvedIslamicEvent> eventsOn(HijriDate date) =>
      IslamicEventsCatalog.onDate(date);

  String? noteFor(HijriDate date) => _notes[date.toString()];

  void goToNextMonth() {
    _displayedMonth = _displayedMonth.addMonths(1);
    notifyListeners();
  }

  void goToPreviousMonth() {
    _displayedMonth = _displayedMonth.addMonths(-1);
    notifyListeners();
  }

  void goToToday() {
    _displayedMonth = today;
    _selectedDate = today;
    notifyListeners();
  }

  void selectDate(HijriDate date) {
    _selectedDate = date;
    if (!date.isSameMonth(_displayedMonth)) {
      _displayedMonth = date;
    }
    notifyListeners();
  }

  Future<void> saveNote(HijriDate date, String note) async {
    final key = date.toString();
    if (note.trim().isEmpty) {
      _notes.remove(key);
    } else {
      _notes[key] = note;
    }
    notifyListeners();
    unawaited(_repository.setNote(key, note));
  }
}
