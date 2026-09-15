import 'package:quran_app/features/tags/domain/ayah_tag.dart';
import 'package:quran_app/features/tags/domain/tag.dart';
import 'package:quran_app/features/tags/domain/tag_repository.dart';

/// In-memory [TagRepository] for widget tests — see [FakeBookmarkRepository]
/// for why: sqflite's I/O never completes inside a widget test's FakeAsync
/// zone. The storage layer itself is covered against a real database in
/// `tag_repository_test.dart`.
class FakeTagRepository implements TagRepository {
  final List<Tag> tagRows = [];
  final List<AyahTag> ayahTagRows = [];

  int _nextTagId = 1;
  int _nextAyahTagId = 1;

  @override
  Future<List<Tag>> getTags() async =>
      [...tagRows]
        ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));

  @override
  Future<Tag> getOrCreateTag(String name) async {
    final trimmed = name.trim();
    final existing = tagRows.where(
      (tag) => tag.name.toLowerCase() == trimmed.toLowerCase(),
    );
    if (existing.isNotEmpty) return existing.first;

    final stored = Tag(
      id: _nextTagId++,
      name: trimmed,
      createdAt: DateTime.now(),
    );
    tagRows.add(stored);
    return stored;
  }

  @override
  Future<bool> deleteTag(int tagId) async {
    final before = tagRows.length;
    tagRows.removeWhere((tag) => tag.id == tagId);
    ayahTagRows.removeWhere((link) => link.tagId == tagId);
    return tagRows.length != before;
  }

  @override
  Future<List<Tag>> getTagsForAyah(int surahId, int ayahNumber) async {
    final tagIds = ayahTagRows
        .where(
          (link) => link.surahId == surahId && link.ayahNumber == ayahNumber,
        )
        .map((link) => link.tagId)
        .toSet();
    return tagRows.where((tag) => tagIds.contains(tag.id)).toList();
  }

  @override
  Future<List<AyahTag>> getAyahsForTag(int tagId) async =>
      [...ayahTagRows.where((link) => link.tagId == tagId)]..sort(_byPage);

  /// Mirrors [AyahTagTable.orderByPage]: page 1 → 604, then surah, ayah and
  /// insertion order to break ties.
  static int _byPage(AyahTag a, AyahTag b) {
    final byPage = a.pageNumber.compareTo(b.pageNumber);
    if (byPage != 0) return byPage;
    final bySurah = a.surahId.compareTo(b.surahId);
    if (bySurah != 0) return bySurah;
    final byAyah = a.ayahNumber.compareTo(b.ayahNumber);
    if (byAyah != 0) return byAyah;
    return (a.id ?? 0).compareTo(b.id ?? 0);
  }

  @override
  Future<List<AyahTag>> getTaggedAyahsForPage(int pageNumber) async => [
    ...ayahTagRows.where((link) => link.pageNumber == pageNumber),
  ];

  @override
  Future<AyahTag> tagAyah({
    required int tagId,
    required int surahId,
    required int ayahNumber,
    required int pageNumber,
  }) async {
    final existing = ayahTagRows.where(
      (link) =>
          link.tagId == tagId &&
          link.surahId == surahId &&
          link.ayahNumber == ayahNumber,
    );
    if (existing.isNotEmpty) return existing.first;

    final stored = AyahTag(
      id: _nextAyahTagId++,
      tagId: tagId,
      surahId: surahId,
      ayahNumber: ayahNumber,
      pageNumber: pageNumber,
      createdAt: DateTime.now(),
    );
    ayahTagRows.add(stored);
    return stored;
  }

  @override
  Future<bool> untagAyah({
    required int tagId,
    required int surahId,
    required int ayahNumber,
  }) async {
    final before = ayahTagRows.length;
    ayahTagRows.removeWhere(
      (link) =>
          link.tagId == tagId &&
          link.surahId == surahId &&
          link.ayahNumber == ayahNumber,
    );
    return ayahTagRows.length != before;
  }
}
