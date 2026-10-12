import 'package:quran_app/features/tags/domain/hadith_tag_repository.dart';
import 'package:quran_app/features/tags/domain/tag.dart';

/// In-memory [HadithTagRepository] for widget tests — the same reason
/// [FakeTagRepository] stands in for the sqflite-backed one.
class FakeHadithTagRepository implements HadithTagRepository {
  final List<Tag> tagRows;
  final Set<(int tagId, int hadithId)> links = {};

  FakeHadithTagRepository({this.tagRows = const []});

  @override
  Future<List<Tag>> getTagsForHadith(int hadithId) async {
    final tagIds = links
        .where((link) => link.$2 == hadithId)
        .map((link) => link.$1)
        .toSet();
    return tagRows.where((tag) => tagIds.contains(tag.id)).toList();
  }

  @override
  Future<void> tagHadith({
    required int tagId,
    required int hadithId,
    String? hadithKey,
  }) async {
    links.add((tagId, hadithId));
  }

  @override
  Future<bool> untagHadith({required int tagId, required int hadithId}) async {
    return links.remove((tagId, hadithId));
  }
}
