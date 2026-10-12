import '../../../l10n/l10n.dart';
import '../domain/quran_metadata_repository.dart';

/// The label to show in a marker popup for [pageNumber] having just been
/// reached, or null when it opens no Juz'.
///
/// Maqra' boundaries used to raise their own "Maqra' N" popup here too, but
/// no longer do — only a Juz' opening is announced.
String? readerMarkerLabelFor(
  AppLocalizations l10n,
  QuranMetadataRepository repository,
  int pageNumber,
) {
  for (final juz in repository.getJuzList()) {
    if (juz.startPage == pageNumber) return l10n.commonJuzNumber(juz.number);
  }

  return null;
}
