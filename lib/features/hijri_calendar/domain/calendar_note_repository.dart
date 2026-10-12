/// Personal reminders/notes a reader attaches to a Hijri calendar day,
/// keyed by that day's `HijriDate.toString()` (e.g. `"1446-09-01"`).
abstract class CalendarNoteRepository {
  Map<String, String> getNotes();
  Future<void> setNote(String dateKey, String note);
  Future<void> removeNote(String dateKey);
}
