import 'package:flutter/foundation.dart';

/// One ayah filed under one [Tag] — a row of the many-to-many link between
/// ayahs and tags.
///
/// [pageNumber] is denormalised at the moment the ayah is tagged, the same
/// way [Bookmark] denormalises its Surah/Ayah/Juz' context: the tagged-ayahs
/// list renders straight from this row, with no page lookup to fail or drift
/// out of step with what was actually tagged.
@immutable
class AyahTag {
  /// Row id, assigned by the database. Null before the link is stored.
  final int? id;

  final int tagId;
  final int surahId;
  final int ayahNumber;
  final int pageNumber;

  /// When this ayah was linked to the tag. Kept for reference and as a
  /// tie-breaker; the tagged-ayahs list is sorted by [pageNumber] (1 → 604),
  /// not by this.
  final DateTime createdAt;

  const AyahTag({
    required this.tagId,
    required this.surahId,
    required this.ayahNumber,
    required this.pageNumber,
    required this.createdAt,
    this.id,
  });

  AyahTag copyWith({
    int? id,
    int? tagId,
    int? surahId,
    int? ayahNumber,
    int? pageNumber,
    DateTime? createdAt,
  }) {
    return AyahTag(
      id: id ?? this.id,
      tagId: tagId ?? this.tagId,
      surahId: surahId ?? this.surahId,
      ayahNumber: ayahNumber ?? this.ayahNumber,
      pageNumber: pageNumber ?? this.pageNumber,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  /// Equality by the same triple the table's own unique index enforces: one
  /// ayah cannot be linked to the same tag twice.
  @override
  bool operator ==(Object other) =>
      other is AyahTag &&
      other.tagId == tagId &&
      other.surahId == surahId &&
      other.ayahNumber == ayahNumber;

  @override
  int get hashCode => Object.hash(tagId, surahId, ayahNumber);

  @override
  String toString() =>
      'AyahTag(tagId: $tagId, surah: $surahId, ayah: $ayahNumber)';
}
