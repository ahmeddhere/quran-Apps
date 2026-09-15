import '../domain/audio_download_repository.dart';
import 'audio_download_database_data_source.dart';

/// SQLite-backed [AudioDownloadRepository].
class AudioDownloadRepositoryImpl implements AudioDownloadRepository {
  final AudioDownloadDatabaseDataSource _dataSource;

  const AudioDownloadRepositoryImpl(this._dataSource);

  @override
  Future<Set<String>> downloadedFileNames({
    required int reciterId,
    required Iterable<String> fileNames,
  }) => _dataSource.downloadedFileNames(
    reciterId: reciterId,
    fileNames: fileNames,
  );

  @override
  Future<void> recordDownloaded({
    required int reciterId,
    required String fileName,
  }) => _dataSource.recordDownloaded(reciterId: reciterId, fileName: fileName);

  @override
  Future<Set<int>> reciterIdsWithDownloads() =>
      _dataSource.reciterIdsWithDownloads();

  @override
  Future<void> forgetDownloaded({
    required int reciterId,
    required Iterable<String> fileNames,
  }) =>
      _dataSource.forgetDownloaded(reciterId: reciterId, fileNames: fileNames);
}
