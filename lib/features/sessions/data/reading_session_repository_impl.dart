import '../domain/reading_session.dart';
import '../domain/reading_session_repository.dart';
import 'reading_session_database_data_source.dart';

/// SQLite-backed reading-session repository.
///
/// A thin domain face over [ReadingSessionDatabaseDataSource]: the data
/// source owns the SQL, this owns the one rule that is not SQL — stamping
/// `lastReadAt` on every save.
class ReadingSessionRepositoryImpl implements ReadingSessionRepository {
  final ReadingSessionDatabaseDataSource _dataSource;

  const ReadingSessionRepositoryImpl(this._dataSource);

  @override
  Future<List<ReadingSession>> getSessions() => _dataSource.getAll();

  @override
  Future<ReadingSession> saveSession(ReadingSession session) {
    return _dataSource.upsert(session.copyWith(lastReadAt: DateTime.now()));
  }

  @override
  Future<bool> deleteSession(String id) async =>
      await _dataSource.delete(id) > 0;

  @override
  Future<ReadingSession?> activate(String id) => _dataSource.activate(id);
}
