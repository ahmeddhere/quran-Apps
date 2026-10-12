import '../domain/hadith_tag_repository.dart';
import '../domain/tag.dart';
import 'hadith_tag_database_data_source.dart';

/// SQLite-backed [HadithTagRepository] — a thin pass-through to
/// [HadithTagDatabaseDataSource], the same shape `TagRepositoryImpl` has
/// over `TagDatabaseDataSource`.
class HadithTagRepositoryImpl implements HadithTagRepository {
  final HadithTagDatabaseDataSource _dataSource;

  const HadithTagRepositoryImpl(this._dataSource);

  @override
  Future<List<Tag>> getTagsForHadith(int hadithId) =>
      _dataSource.getTagsForHadith(hadithId);

  @override
  Future<void> tagHadith({
    required int tagId,
    required int hadithId,
    String? hadithKey,
  }) => _dataSource.tagHadith(
    tagId: tagId,
    hadithId: hadithId,
    hadithKey: hadithKey,
  );

  @override
  Future<bool> untagHadith({required int tagId, required int hadithId}) =>
      _dataSource.untagHadith(tagId: tagId, hadithId: hadithId);
}
