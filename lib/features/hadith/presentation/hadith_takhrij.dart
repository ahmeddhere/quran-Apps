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

  /// Every number of the entry, as printed ("3993، 3994") — see
  /// [Hadith.numberLabel].
  final String? hadithNumber;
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
      hadithNumber: hadith.numberLabel(),
      grade: hadith.grade,
      reference: hadith.citation,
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

/// [chapter]'s heading exactly as the edition prints it ("كتاب : الإيمان",
/// "مسند أبي بكر الصديق") — no number or "كتاب" added in front, since the
/// title already says what it is.
String hadithChapterHeading(HadithChapter chapter) => chapter.displayTitle;

/// [baab]'s heading as the edition prints it ("باب : …"), or "تابع …" for
/// an untitled one — see [HadithBaab.displayTitle].
String hadithBaabHeading(HadithBaab baab) => baab.displayTitle;

/// "حديث رقم 1" — or, for hadiths the edition joins into one entry, every
/// number it stores for them ("حديث رقم 3993، 3994"; see
/// [Hadith.hadithNumbers]) — wherever a hadith number is shown. A hadith
/// with no number (rare — see [Hadith.hadithNumber]) has no number to show.
String? hadithNumberLine(Hadith hadith) {
  final number = hadith.numberLabel();
  return number == null ? null : 'حديث رقم $number';
}
