import 'package:flutter/foundation.dart';

/// A reciter whose Quran recitation audio can be played ayah by ayah.
///
/// [baseUrl] points at the folder that holds one audio file per ayah (a
/// "gapped" recitation, as opposed to one file per surah with no silence
/// between ayahs); every reciter this app ships is served from
/// EveryAyah.com's `/data/` catalog. [databaseName] only applies to a
/// [isGapless] reciter — it names the local timing database that maps ayah
/// boundaries inside that reciter's per-surah files — so it is null for a
/// gapped reciter, which needs no such lookup.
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
