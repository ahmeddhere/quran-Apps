import 'package:flutter/foundation.dart';

/// Where the reader last was inside the Hadith feature — which of the Nine
/// Books, which chapter within it, and which hadith.
///
/// All three are kept, not just [hadithId], because restoring is conditional
/// on *where the reader is heading*: opening the same book and chapter they
/// left should land on the hadith they left, while opening a different
/// chapter should start at its beginning. A lone hadith id could not tell
/// those two cases apart without a database lookup first.
@immutable
class HadithReadingPosition {
  /// The `HadithBook.id` of the collection being read.
  final int bookId;

  /// The `HadithChapter.id` of the chapter the hadith belongs to.
  final int chapterId;

  /// The `Hadith.id` — unique across the whole corpus, not per-chapter.
  final int hadithId;

  /// The hadith's stable `Hadith.hadithKey`, which the three ids above are
  /// re-resolved from if `assets/hadith.db` is ever renumbered. Null for a
  /// position saved before keys existed.
  final String? hadithKey;

  const HadithReadingPosition({
    required this.bookId,
    required this.chapterId,
    required this.hadithId,
    this.hadithKey,
  });

  /// Whether this position belongs to [chapterId] of [bookId] — the question
  /// `HadithListScreen` asks before restoring. Both have to match: a chapter
  /// id is only unique within its own collection.
  bool isIn({required int bookId, required int chapterId}) =>
      this.bookId == bookId && this.chapterId == chapterId;

  @override
  bool operator ==(Object other) =>
      other is HadithReadingPosition &&
      other.bookId == bookId &&
      other.chapterId == chapterId &&
      other.hadithId == hadithId;

  @override
  int get hashCode => Object.hash(bookId, chapterId, hadithId);

  @override
  String toString() =>
      'HadithReadingPosition(book: $bookId, chapter: $chapterId, '
      'hadith: $hadithId)';
}
