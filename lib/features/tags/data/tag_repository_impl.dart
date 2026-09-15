import '../domain/ayah_tag.dart';
import '../domain/tag.dart';
import '../domain/tag_repository.dart';
import 'tag_database_data_source.dart';

/// SQLite-backed tag repository.
///
/// A thin domain face over [TagDatabaseDataSource] — see
/// `BookmarkRepositoryImpl` for the same shape. There are no domain-level
/// rules to add on top here: timestamping and deduplication are already the
/// data source's job, because `getOrCreateTag` and `tagAyah` both need a
/// transaction to do it safely, which this layer does not have a reason to
/// wrap a second time.
class TagRepositoryImpl implements TagRepository {
  final TagDatabaseDataSource _dataSource;

  const TagRepositoryImpl(this._dataSource);

  @override
  Future<List<Tag>> getTags() => _dataSource.getAllTags();

  @override
  Future<Tag> getOrCreateTag(String name) => _dataSource.getOrCreateTag(name);

  @override
  Future<bool> deleteTag(int tagId) async =>
      await _dataSource.deleteTag(tagId) > 0;

  @override
  Future<List<Tag>> getTagsForAyah(int surahId, int ayahNumber) =>
      _dataSource.getTagsForAyah(surahId, ayahNumber);

  @override
  Future<List<AyahTag>> getAyahsForTag(int tagId) =>
      _dataSource.getAyahsForTag(tagId);

  @override
  Future<List<AyahTag>> getTaggedAyahsForPage(int pageNumber) =>
      _dataSource.getTaggedAyahsForPage(pageNumber);

  @override
  Future<AyahTag> tagAyah({
    required int tagId,
    required int surahId,
    required int ayahNumber,
    required int pageNumber,
  }) => _dataSource.tagAyah(
    tagId: tagId,
    surahId: surahId,
    ayahNumber: ayahNumber,
    pageNumber: pageNumber,
  );

  @override
  Future<bool> untagAyah({
    required int tagId,
    required int surahId,
    required int ayahNumber,
  }) => _dataSource.untagAyah(
    tagId: tagId,
    surahId: surahId,
    ayahNumber: ayahNumber,
  );
}
