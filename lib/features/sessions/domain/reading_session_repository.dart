import 'reading_session.dart';

/// Persists reading sessions across app sessions (the other sense of the
/// word — an app launch).
///
/// Every method may throw [AppDatabaseException]; callers are expected to
/// surface that rather than let it escape into the widget tree.
abstract class ReadingSessionRepository {
  /// Saved sessions, most recently read first.
  Future<List<ReadingSession>> getSessions();

  /// Inserts [session], or overwrites the row with the same id. Stamps
  /// [ReadingSession.lastReadAt] to now — every save is itself an instance of
  /// the session being read. Returns the stored row.
  Future<ReadingSession> saveSession(ReadingSession session);

  /// Removes the session with [id]. Returns whether one went.
  Future<bool> deleteSession(String id);

  /// Makes [id] the one active session of its kind — Mushaf or Hadith —
  /// clearing the flag on every other row of that kind in the same
  /// transaction, so each reader never has more than one. Returns the newly
  /// active row, or null if [id] does not exist.
  Future<ReadingSession?> activate(String id);
}
