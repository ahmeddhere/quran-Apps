import 'package:quran_app/features/sessions/domain/reading_session.dart';
import 'package:quran_app/features/sessions/domain/reading_session_repository.dart';

/// In-memory [ReadingSessionRepository] for widget tests — the same reason
/// [FakeBookmarkRepository] stands in for the sqflite-backed one.
class FakeReadingSessionRepository implements ReadingSessionRepository {
  final Map<String, ReadingSession> rows = {};

  /// When set, every write throws this instead of succeeding.
  Object? failWith;

  @override
  Future<List<ReadingSession>> getSessions() async {
    final list = rows.values.toList()
      ..sort((a, b) => b.lastReadAt.compareTo(a.lastReadAt));
    return list;
  }

  @override
  Future<ReadingSession> saveSession(ReadingSession session) async {
    _throwIfFailing();
    final stored = session.copyWith(lastReadAt: DateTime.now());
    rows[stored.id] = stored;
    return stored;
  }

  @override
  Future<bool> deleteSession(String id) async {
    _throwIfFailing();
    return rows.remove(id) != null;
  }

  @override
  Future<ReadingSession?> activate(String id) async {
    _throwIfFailing();
    final target = rows[id];
    if (target == null) return null;
    // Scoped to [id]'s own kind, the same as the real data source.
    for (final entry in rows.entries.toList()) {
      if (entry.value.kind != target.kind) continue;
      rows[entry.key] = entry.value.copyWith(isActive: entry.key == id);
    }
    return rows[id];
  }

  void _throwIfFailing() {
    final failure = failWith;
    if (failure != null) throw failure;
  }
}
