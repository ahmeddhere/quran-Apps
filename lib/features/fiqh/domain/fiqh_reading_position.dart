import 'package:flutter/foundation.dart';

/// Where the reader last was inside a Fiqh book — which book, and which of
/// its [FiqhBook.entries] the section reader was showing.
///
/// [bookTitle] is the Arabic title `FiqhLevel.books` lists the book under —
/// the same key `FiqhBookTexts.load` opens it by.
@immutable
class FiqhReadingPosition {
  final String bookTitle;

  /// Index into the book's `FiqhBook.entries` — the section reader's page.
  final int entryIndex;

  /// That entry's own title, kept so the Sessions list can say where a
  /// session is without opening the book first. Null when not known.
  final String? entryTitle;

  const FiqhReadingPosition({
    required this.bookTitle,
    required this.entryIndex,
    this.entryTitle,
  });

  @override
  bool operator ==(Object other) =>
      other is FiqhReadingPosition &&
      other.bookTitle == bookTitle &&
      other.entryIndex == entryIndex;

  @override
  int get hashCode => Object.hash(bookTitle, entryIndex);

  @override
  String toString() => 'FiqhReadingPosition("$bookTitle", entry: $entryIndex)';
}
