import 'package:flutter/foundation.dart';

/// A private note a reader has written against one hadith — unlike
/// `WordNote` (one slot per word), a hadith can carry several: study notes
/// accumulate over separate readings rather than replacing each other.
@immutable
class HadithNote {
  /// Row id, assigned by the database. Null before the note is stored.
  final int? id;

  final int hadithId;
  final String text;
  final DateTime createdAt;
  final DateTime updatedAt;

  const HadithNote({
    required this.hadithId,
    required this.text,
    required this.createdAt,
    required this.updatedAt,
    this.id,
  });

  HadithNote copyWith({
    int? id,
    int? hadithId,
    String? text,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return HadithNote(
      id: id ?? this.id,
      hadithId: hadithId ?? this.hadithId,
      text: text ?? this.text,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is HadithNote &&
      other.id == id &&
      other.hadithId == hadithId &&
      other.text == text;

  @override
  int get hashCode => Object.hash(id, hadithId, text);

  @override
  String toString() => 'HadithNote(#$id hadith $hadithId "$text")';
}
