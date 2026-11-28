import 'package:flutter/foundation.dart';

/// A short handwritten-style reminder a reader has pinned to a single word of
/// the Mushaf — the digital counterpart of the interlinear notes Talibul Ilm
/// pencil between the lines of their books.
///
/// Anchored to a word rather than an ayah: [wordIndex] is the
/// `WordBbox.wordPosition` the reader's touch-and-hold resolved to, so only
/// that one word is marked on the page and its popup opens above it. [pageNumber] is
/// denormalised at save time — the same way [AyahTag] carries its page — so
/// the reader's overlay renders straight from these rows with no page lookup
/// to drift out of step.
///
/// [text] is capped hard at [maxLength] characters at the input, keeping a
/// note a short reminder that fits its small popup.
@immutable
class WordNote {
  /// The character ceiling enforced on [text] — short enough for a glance,
  /// long enough for a reminder like "mercy, not anger".
  static const int maxLength = 25;

  /// Row id, assigned by the database. Null before the note is stored.
  final int? id;

  final int surahNumber;
  final int ayahNumber;

  /// The `WordBbox.wordPosition` this note is pinned to. 0 is an ayah's
  /// number roundel; 1 onward are its words in recitation order.
  final int wordIndex;

  final int pageNumber;
  final String text;

  final DateTime createdAt;
  final DateTime updatedAt;

  const WordNote({
    required this.surahNumber,
    required this.ayahNumber,
    required this.wordIndex,
    required this.pageNumber,
    required this.text,
    required this.createdAt,
    required this.updatedAt,
    this.id,
  });

  WordNote copyWith({
    int? id,
    int? surahNumber,
    int? ayahNumber,
    int? wordIndex,
    int? pageNumber,
    String? text,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return WordNote(
      id: id ?? this.id,
      surahNumber: surahNumber ?? this.surahNumber,
      ayahNumber: ayahNumber ?? this.ayahNumber,
      wordIndex: wordIndex ?? this.wordIndex,
      pageNumber: pageNumber ?? this.pageNumber,
      text: text ?? this.text,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is WordNote &&
      other.surahNumber == surahNumber &&
      other.ayahNumber == ayahNumber &&
      other.wordIndex == wordIndex &&
      other.text == text;

  @override
  int get hashCode => Object.hash(surahNumber, ayahNumber, wordIndex, text);

  @override
  String toString() => 'WordNote($surahNumber:$ayahNumber w$wordIndex "$text")';
}
