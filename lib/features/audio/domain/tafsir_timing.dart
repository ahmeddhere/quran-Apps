import 'package:flutter/foundation.dart';

/// Where one ayah's tafsir sits inside a reciter's audio file.
///
/// Both bounds are milliseconds from the start of the file, exactly as the
/// timing source gives them — nothing here rounds them or converts to seconds,
/// because the player seeks in milliseconds too.
@immutable
class TafsirTiming {
  /// Audio file this timing points into, as named in the reciter's catalog.
  final String fileName;

  final int surahNumber;
  final int ayahNumber;

  /// Offset the ayah's tafsir begins at, in milliseconds.
  final int startMs;

  /// Offset it ends at, in milliseconds. Always greater than [startMs] for a
  /// timing that passes [isValid].
  final int endMs;

  const TafsirTiming({
    required this.fileName,
    required this.surahNumber,
    required this.ayahNumber,
    required this.startMs,
    required this.endMs,
  });

  /// Whether this timing is coherent enough to store.
  ///
  /// The database enforces types and uniqueness but not these ranges, so the
  /// importer checks them and counts what it rejects rather than writing a row
  /// the player could never seek to — a zero-length span, a negative offset,
  /// or a surah/ayah that does not exist.
  bool get isValid =>
      fileName.isNotEmpty &&
      surahNumber >= 1 &&
      surahNumber <= 114 &&
      ayahNumber >= 1 &&
      startMs >= 0 &&
      startMs < endMs;

  @override
  bool operator ==(Object other) =>
      other is TafsirTiming &&
      other.fileName == fileName &&
      other.surahNumber == surahNumber &&
      other.ayahNumber == ayahNumber &&
      other.startMs == startMs &&
      other.endMs == endMs;

  @override
  int get hashCode =>
      Object.hash(fileName, surahNumber, ayahNumber, startMs, endMs);

  @override
  String toString() =>
      'TafsirTiming($fileName $surahNumber:$ayahNumber $startMs-$endMs ms)';
}
