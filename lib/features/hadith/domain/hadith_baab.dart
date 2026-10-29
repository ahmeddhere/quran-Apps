import 'package:flutter/foundation.dart';

import 'hadith_chapter.dart';

/// One باب within a [HadithChapter] (a كتاب) — sunnah.com's "Chapter: …"
/// heading, the third step of Book → Chapter → Baab → Hadith. Only the
/// collections sunnah.com marks Baabs up for have any (Bukhari, Muslim, Abu
/// Dawud, Tirmidhi, Nasa'i, Ibn Majah, and Muwatta Malik's Kitab 42); a
/// Kitab with none goes straight to its hadith list.
@immutable
class HadithBaab {
  final int id;
  final int chapterId;

  /// sunnah.com's printed label, e.g. "12" — absent or repeated for some
  /// unnumbered sub-headings, so never used for ordering (that's [id]).
  final String? baabNumber;
  final String? titleAr;
  final String? titleEn;

  /// The Baab's own lead-in text under its heading — al-Bukhari's tarjama
  /// verses and athar, Muslim's Introduction prose. Null for most Baabs.
  final String? introAr;
  final String? introEn;

  /// For an untitled Baab (see [isUntitled]), the title of the nearest
  /// titled Baab before it in the same Kitab — set by [withContinuations].
  /// An untitled باب in these books (al-Bukhari's "باب بلا ترجمة" most of
  /// all) is read as a continuation of the Baab before it, so that is the
  /// name it is shown under rather than a bare "باب".
  final String? continuesFrom;

  const HadithBaab({
    required this.id,
    required this.chapterId,
    required this.baabNumber,
    required this.titleAr,
    required this.titleEn,
    this.introAr,
    this.introEn,
    this.continuesFrom,
  });

  /// Whether sunnah.com gives this Baab no name of its own — its Arabic
  /// title is missing or just the word "باب" (with or without vowels,
  /// direction marks or stray punctuation, all of which the data has).
  bool get isUntitled => _isBareTitle(titleAr);

  /// Arabic first, as for [HadithChapter.displayTitle]. An untitled Baab is
  /// shown as the continuation of the titled one before it ("تابع باب …"),
  /// else by its English title, else by its number — never as a bare
  /// "باب".
  String get displayTitle {
    if (!isUntitled) return titleAr!.trim();
    if (continuesFrom case final previous?) return 'تابع $previous';
    final english = titleEn?.trim();
    if (english != null && english.isNotEmpty) return english;
    return 'باب ${baabNumber ?? ''}'.trim();
  }

  HadithBaab copyWith({String? continuesFrom}) => HadithBaab(
    id: id,
    chapterId: chapterId,
    baabNumber: baabNumber,
    titleAr: titleAr,
    titleEn: titleEn,
    introAr: introAr,
    introEn: introEn,
    continuesFrom: continuesFrom ?? this.continuesFrom,
  );

  /// [baabs] — one Kitab's, in page order — with every untitled Baab's
  /// [continuesFrom] set to the title of the nearest titled Baab before it.
  /// One before the Kitab's first titled Baab keeps none.
  static List<HadithBaab> withContinuations(List<HadithBaab> baabs) {
    String? previous;
    int? previousChapter;
    return [
      for (final baab in baabs)
        () {
          if (baab.chapterId != previousChapter) {
            previous = null;
            previousChapter = baab.chapterId;
          }
          if (!baab.isUntitled) {
            previous = baab.titleAr!.trim();
            return baab;
          }
          return previous == null
              ? baab
              : baab.copyWith(continuesFrom: previous);
        }(),
    ];
  }
}

/// Diacritics (U+064B-U+065F, U+0670), direction marks (LRM/RLM),
/// punctuation and spaces — what is left to strip before deciding a title is
/// nothing but "باب".
final RegExp _titleNoise = RegExp(
  '[${String.fromCharCode(0x064B)}-${String.fromCharCode(0x065F)}'
  '${String.fromCharCode(0x0670)}${String.fromCharCode(0x200E)}'
  '${String.fromCharCode(0x200F)}\\s().:\\-،]',
);

bool _isBareTitle(String? title) {
  if (title == null) return true;
  final bare = title.replaceAll(_titleNoise, '');
  return bare.isEmpty || bare == 'باب';
}

/// A Baab found by search, with the Kitab it belongs to — what opening it
/// needs (`HadithBaabListScreen.openSection` takes both).
@immutable
class HadithBaabMatch {
  final HadithBaab baab;
  final HadithChapter chapter;

  const HadithBaabMatch({required this.baab, required this.chapter});
}
