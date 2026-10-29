import 'package:flutter/foundation.dart';

/// A reciter whose Quran recitation audio can be played ayah by ayah.
///
/// For a gapped reciter, [baseUrl] points at the folder that holds one audio
/// file per ayah (`SSSAAA.mp3`, see `EveryAyahReciters`). For an [isGapless]
/// one it is the folder holding one file per surah (`SSS.mp3`, see
/// `GaplessReciters`), and each ayah is a span inside that file, found
/// through `RecitationTimings`. [databaseName] is unused.
@immutable
class Reciter {
  final int id;
  final String name;
  final String baseUrl;
  final bool isGapless;

  /// Whether this reciter is also available as a gapless recitation
  /// elsewhere in the app, in addition to this gapped entry.
  final bool hasGaplessAlternative;
  final String? databaseName;

  const Reciter({
    required this.id,
    required this.name,
    required this.baseUrl,
    required this.isGapless,
    this.hasGaplessAlternative = false,
    this.databaseName,
  });

  @override
  bool operator ==(Object other) => other is Reciter && other.id == id;

  @override
  int get hashCode => id.hashCode;

  @override
  String toString() => 'Reciter(id: $id, name: $name)';
}
