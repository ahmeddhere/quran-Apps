/// A reciter whose per-ayah recitation audio is hosted on EveryAyah.com.
///
/// [key] is EveryAyah's own "subfolder" identifier (e.g. `Alafasy_128kbps`) —
/// stable across app versions, used both to build download URLs and as the
/// row identity in the audio database, so it must never be reassigned once
/// shipped.
class Reciter {
  final String key;
  final String name;
  final String bitrate;

  const Reciter({required this.key, required this.name, required this.bitrate});

  @override
  bool operator ==(Object other) => other is Reciter && other.key == key;

  @override
  int get hashCode => key.hashCode;
}
