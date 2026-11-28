import 'hizb.dart';
import 'maqra.dart';
import 'quran_metadata_repository.dart';

/// Where a Mushaf page sits in the Quran's divisions: its Juz', the Hizb
/// within it, and how far into that Hizb its Maqra' has reached.
///
/// Every number here is read off the database's own `juz`, `hizb` and `maqra`
/// rows (see [sectionForPage]); nothing is derived from a page or Maqra'
/// number by arithmetic.
class QuranSection {
  final int juzNumber;

  /// Null only for a database without Hizb rows.
  final int? hizbNumber;

  /// Which quarter of [hizbNumber] the page's Maqra' opens: 0 for the Maqra'
  /// that opens the Hizb itself, then 1, 2, 3 for the ¼, ½ and ¾ marks a
  /// Mushaf margin prints. Null when the page's Maqra' is unknown.
  final int? hizbQuarter;

  /// The Maqra' the page belongs to, 1..240 Mushaf-wide.
  final int? maqraNumber;

  const QuranSection({
    required this.juzNumber,
    this.hizbNumber,
    this.hizbQuarter,
    this.maqraNumber,
  });

  @override
  bool operator ==(Object other) =>
      other is QuranSection &&
      other.juzNumber == juzNumber &&
      other.hizbNumber == hizbNumber &&
      other.hizbQuarter == hizbQuarter &&
      other.maqraNumber == maqraNumber;

  @override
  int get hashCode =>
      Object.hash(juzNumber, hizbNumber, hizbQuarter, maqraNumber);
}

/// The section [pageNumber] belongs to.
///
/// The page's Maqra' comes from [QuranMetadataRepository.maqraForPage], so a
/// page two Maqra' share answers with the one that opens on it, the same
/// rule the reader index uses for its current marker. The Hizb is the last
/// one whose opening verse is at or before that Maqra's, and the quarter is
/// how many Maqra' of the same Juz' open between the two. In the bundled
/// database every Hizb opens on a Maqra' and every Juz' on a Hizb, so this
/// lands on the ¼/½/¾ marks exactly.
QuranSection sectionForPage(QuranMetadataRepository repository, int pageNumber) {
  final maqra = repository.maqraForPage(pageNumber);
  final hizbList = repository.getHizbList();

  if (maqra == null) {
    // No Maqra' rows: fall back to the Hizb by its page range alone.
    Hizb? hizb;
    for (final candidate in hizbList) {
      if (candidate.startPage > pageNumber) break;
      hizb = candidate;
    }
    return QuranSection(
      juzNumber: repository.getPage(pageNumber).juzNumber,
      hizbNumber: hizb?.number,
    );
  }

  Hizb? hizb;
  for (final candidate in hizbList) {
    if (_compareVerse(
          candidate.startSurahId,
          candidate.startAyahNumber,
          maqra.startSurahId,
          maqra.startAyahNumber,
        ) >
        0) {
      break;
    }
    hizb = candidate;
  }

  int? quarter;
  if (hizb != null) {
    var count = 0;
    for (final sibling in repository.getMaqraForJuz(maqra.juzNumber)) {
      if (_opensAtOrAfter(sibling, hizb) && sibling.number <= maqra.number) {
        count++;
      }
    }
    // Zero only if the Hizb opened in an earlier Juz' than its Maqra' —
    // never the case in the bundled data — which leaves nothing to count.
    if (count > 0) quarter = count - 1;
  }

  return QuranSection(
    juzNumber: maqra.juzNumber,
    hizbNumber: hizb?.number,
    hizbQuarter: quarter,
    maqraNumber: maqra.number,
  );
}

bool _opensAtOrAfter(Maqra maqra, Hizb hizb) =>
    _compareVerse(
      maqra.startSurahId,
      maqra.startAyahNumber,
      hizb.startSurahId,
      hizb.startAyahNumber,
    ) >=
    0;

int _compareVerse(int surahA, int ayahA, int surahB, int ayahB) =>
    surahA != surahB ? surahA.compareTo(surahB) : ayahA.compareTo(ayahB);
