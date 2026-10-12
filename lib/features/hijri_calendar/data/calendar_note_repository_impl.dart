import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../domain/calendar_note_repository.dart';

/// Stores calendar notes as one JSON-encoded map in [SharedPreferences] —
/// the same approach [TasbihRepositoryImpl] takes for its per-dhikr maps,
/// which is simpler than a table for state this small and never queried by
/// anything but the calendar screen.
class CalendarNoteRepositoryImpl implements CalendarNoteRepository {
  static const _notesKey = 'hijri_calendar.notes';

  final SharedPreferences _prefs;

  CalendarNoteRepositoryImpl(this._prefs);

  @override
  Map<String, String> getNotes() {
    final raw = _prefs.getString(_notesKey);
    if (raw == null) return {};
    final decoded = jsonDecode(raw) as Map<String, dynamic>;
    return decoded.map((key, value) => MapEntry(key, value as String));
  }

  @override
  Future<void> setNote(String dateKey, String note) async {
    final notes = getNotes();
    if (note.trim().isEmpty) {
      notes.remove(dateKey);
    } else {
      notes[dateKey] = note;
    }
    await _prefs.setString(_notesKey, jsonEncode(notes));
  }

  @override
  Future<void> removeNote(String dateKey) async {
    final notes = getNotes();
    notes.remove(dateKey);
    await _prefs.setString(_notesKey, jsonEncode(notes));
  }
}
