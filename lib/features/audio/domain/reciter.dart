import 'package:flutter/foundation.dart';

/// A reciter whose Quran recitation audio can be played ayah by ayah —
/// modelled on Quran for Android's qari: `id, name, url, opusUrl, path,
/// isGapless, db`.
///
/// For a gapped reciter, [baseUrl] points at the folder that holds one MP3
/// per ayah (`SSSAAA.mp3`, see `EveryAyahReciters`). For an [isGapless] one
/// it is the folder holding one MP3 per surah (`SSS.mp3`, see
/// `GaplessReciters`), and each ayah is a span inside that file, found
/// through `RecitationTimings`.
@immutable
class Reciter {
  final int id;
  final String name;

  /// The MP3 base URL (quran_android's `url`).
  final String baseUrl;

  /// The Opus base URL (quran_android's `opusUrl`): the same surah files as
  /// [baseUrl], as `SSS.opus` at about half the size. Null when the server
  /// has no complete Opus set — then MP3 is used. Never probed at run time.
  final String? opusBaseUrl;

  /// The download folder's name under the audio root (quran_android's
  /// `path`). Null keeps the folder this app has always used — the [id] —
  /// so files already on a device stay found.
  final String? path;

  final bool isGapless;

  /// Whether this reciter is also available as a gapless recitation
  /// elsewhere in the app, in addition to this gapped entry.
  final bool hasGaplessAlternative;

  /// The quran.app timing database's name (quran_android's `db`): fetched
  /// from `https://files.quran.app/hafs/databases/audio/<db>.zip` and saved
  /// as `<db>.db` in [folderName]. Null when there is none for these files.
  final String? databaseName;

  const Reciter({
    required this.id,
    required this.name,
    required this.baseUrl,
    required this.isGapless,
    this.opusBaseUrl,
    this.path,
    this.hasGaplessAlternative = false,
    this.databaseName,
  });

  /// The download folder's name: [path], or the [id] as before.
  String get folderName => path ?? id.toString();

  @override
  bool operator ==(Object other) => other is Reciter && other.id == id;

  @override
  int get hashCode => id.hashCode;

  @override
  String toString() => 'Reciter(id: $id, name: $name)';
}
