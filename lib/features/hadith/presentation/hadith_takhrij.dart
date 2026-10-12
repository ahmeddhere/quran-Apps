import '../domain/hadith.dart';
import '../domain/hadith_baab.dart';
import '../domain/hadith_book.dart';
import '../domain/hadith_chapter.dart';

/// The scholarly citation (تخريج) for one hadith — source, book, chapter,
/// number and grade — built from exactly the fields the bundled data
/// actually carries.
///
/// A printed reference conventionally also names a volume and page, which
/// isn't data this app has (the Nine Books were scraped from sunnah.com's
/// own in-book numbering, not a physical print edition — see
/// `HadithRepository`) — [volume]/[page] stay null rather than inventing
/// numbers that would look authoritative and be wrong.
class HadithTakhrij {
  final String source;
  final String bookName;
  final String? chapterTitle;
  final int? volume;
  final int? page;
  final int? hadithNumber;
  final String? grade;
  final String reference;

  const HadithTakhrij({
    required this.source,
    required this.bookName,
    required this.chapterTitle,
    required this.volume,
    required this.page,
    required this.hadithNumber,
    required this.grade,
    required this.reference,
  });

  factory HadithTakhrij.of(
    Hadith hadith,
    HadithBook book,
    HadithChapter? chapter,
  ) {
    return HadithTakhrij(
      source: 'سنة.كوم',
      bookName: book.nameAr,
      chapterTitle: chapter?.displayTitle,
      volume: null,
      page: null,
      hadithNumber: hadith.hadithNumber,
      grade: hadith.grade,
      reference: hadith.reference,
    );
  }

  /// A single line fit for [Clipboard.setData] — "Book, Chapter, hadith No.
  /// N, Grade (reference)" — skipping whichever fields this hadith doesn't
  /// carry rather than leaving a blank.
  String get formatted {
    final parts = <String>[
      bookName,
      ?chapterTitle,
      if (volume case final v?) 'مجلد $v',
      if (page case final p?) 'صفحة $p',
      if (hadithNumber case final n?) 'حديث رقم $n',
      ?grade,
    ];
    return '${parts.join('، ')} ($reference)';
  }
}

/// "كتاب 1: كتاب بدء الوحى" — [chapter]'s heading with its sunnah.com Kitab
/// number ("35b" kept as is), or "كتاب: المقدمة" for an introduction,
/// which sunnah.com leaves unnumbered.
///
/// Labelled كتاب: `HadithChapter` is sunnah.com's own "Book N" division
/// within a collection — the كتاب level of Book → Kitab → Baab → Hadith,
/// with its باب level below it (see [hadithBaabHeading]).
String hadithChapterHeading(HadithChapter chapter) {
  final number = chapter.numberLabel;
  return number == null
      ? 'كتاب: ${chapter.displayTitle}'
      : 'كتاب $number: ${chapter.displayTitle}';
}

/// "باب 12: باب ..." — [baab]'s heading with sunnah.com's own Baab number,
/// or "باب: ..." where sunnah.com prints none (Malik's Kitab 42 and 49).
String hadithBaabHeading(HadithBaab baab) {
  final number = baab.baabNumber;
  return number == null
      ? 'باب: ${baab.displayTitle}'
      : 'باب $number: ${baab.displayTitle}';
}

/// "حديث رقم 1" — [Hadith.hadithNumber], the one number the app identifies
/// a hadith by, wherever a hadith number is shown. A hadith with no number
/// (rare — see [Hadith.hadithNumber]) has no number to show.
String? hadithNumberLine(Hadith hadith) {
  final number = hadith.hadithNumber;
  return number == null ? null : 'حديث رقم $number';
}
