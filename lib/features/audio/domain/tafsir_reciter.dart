/// A Tafsiir Sheikh — a row of `tafsir_reciters`.
///
/// Deliberately not a `Reciter`: Qur'an reciters and Tafsiir Shuyuukh live in
/// separate tables with separate id spaces, so the two are never mixed in a
/// list or looked up through each other.
class TafsirReciter {
  final int id;
  final String name;

  const TafsirReciter({required this.id, required this.name});

  @override
  bool operator ==(Object other) =>
      other is TafsirReciter && other.id == id && other.name == name;

  @override
  int get hashCode => Object.hash(id, name);

  @override
  String toString() => 'TafsirReciter($id, $name)';
}
