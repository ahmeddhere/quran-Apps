import '../domain/quran_metadata_repository.dart';

/// The label to show in a marker popup for [pageNumber] having just been
/// reached, or null when it opens neither a Juz' nor a Maqra'.
///
/// A page that opens a Juz' always opens that Juz's first Maqra' too — the
/// two boundaries coincide — so the Juz' is reported on its own rather than
/// alongside a "Maqra' 1" that would only repeat it.
///
/// Maqra' position is stated within its own Juz' (1..8), matching the label
/// the index already uses for the same portion — see `JuzTile`'s
/// `_MaqraRow` — not its Mushaf-wide number, which nothing else in the app
/// shows a reader.
String? readerMarkerLabelFor(
  QuranMetadataRepository repository,
  int pageNumber,
) {
  for (final juz in repository.getJuzList()) {
    if (juz.startPage == pageNumber) return "Juz' ${juz.number}";
  }

  for (final maqra in repository.getMaqraList()) {
    if (maqra.startPage != pageNumber) continue;
    final ofJuz = repository.getMaqraForJuz(maqra.juzNumber);
    final position = ofJuz.indexWhere((m) => m.number == maqra.number) + 1;
    return "Maqra' $position";
  }

  return null;
}
