/// A single Jalad — one of the seven bound volumes the Mushaf is read in.
///
/// The volumes are named for the days of the week ([name] is "Jumca",
/// "Sabti", …), one volume a day for a khatma a week. Unlike a Juz', a Jalad
/// is a physical division: its boundaries fall wherever the binder put them,
/// which is inside a Juz' six times out of seven.
class Jalad {
  /// Position in the Mushaf, 1..7.
  final int number;

  /// The volume's own name, as the Mushaf prints it.
  final String name;

  final int startPage;
  final int endPage;

  /// The verse this Jalad opens with.
  final int startSurahId;
  final int startAyahNumber;

  const Jalad({
    required this.number,
    required this.name,
    required this.startPage,
    required this.endPage,
    required this.startSurahId,
    required this.startAyahNumber,
  });
}
