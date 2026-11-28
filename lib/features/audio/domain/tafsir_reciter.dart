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

/// One sheikh in a Tafsiir lineup, and how many times in a row he explains
/// each ayah before the next sheikh takes over.
class TafsirLineupEntry {
  /// The most times one sheikh may repeat an ayah.
  static const int maxRepeats = 10;

  final TafsirReciter reciter;
  final int repeats;

  const TafsirLineupEntry(this.reciter, [this.repeats = 1]);

  TafsirLineupEntry withRepeats(int count) =>
      TafsirLineupEntry(reciter, count.clamp(1, maxRepeats));

  @override
  bool operator ==(Object other) =>
      other is TafsirLineupEntry &&
      other.reciter == reciter &&
      other.repeats == repeats;

  @override
  int get hashCode => Object.hash(reciter, repeats);

  @override
  String toString() => 'TafsirLineupEntry($reciter x$repeats)';
}
