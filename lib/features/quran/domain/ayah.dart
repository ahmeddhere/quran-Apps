/// A single verse of the Quran.
class Ayah {
  final int surahId;
  final int ayahNumber;
  final String text;

  const Ayah({
    required this.surahId,
    required this.ayahNumber,
    required this.text,
  });
}
