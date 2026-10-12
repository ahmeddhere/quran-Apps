import 'package:flutter/foundation.dart';

/// One hadith filed under one [Tag] — the many-to-many link between hadiths
/// and tags, the same relationship [AyahTag] has to a Quran ayah.
@immutable
class HadithTag {
  /// Row id, assigned by the database. Null before the link is stored.
  final int? id;

  final int tagId;
  final int hadithId;

  /// When this hadith was linked to the tag. Kept for reference; there is no
  /// page order to sort a hadith's tag list by, unlike [AyahTag].
  final DateTime createdAt;

  const HadithTag({
    required this.tagId,
    required this.hadithId,
    required this.createdAt,
    this.id,
  });

  /// Equality by the same pair the table's own unique index enforces: one
  /// hadith cannot be linked to the same tag twice.
  @override
  bool operator ==(Object other) =>
      other is HadithTag && other.tagId == tagId && other.hadithId == hadithId;

  @override
  int get hashCode => Object.hash(tagId, hadithId);

  @override
  String toString() => 'HadithTag(tagId: $tagId, hadithId: $hadithId)';
}
