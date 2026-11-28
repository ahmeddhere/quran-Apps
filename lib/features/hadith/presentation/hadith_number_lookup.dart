import 'package:flutter/foundation.dart';

import '../domain/hadith.dart';

/// Where "go to hadith [number]" lands inside one book's reading-order list
/// (`HadithProvider.hadithsForBook`) — see [resolveHadithNumber].
@immutable
class HadithNumberTarget {
  /// Every index in the book's list whose [Hadith.hadithNumber] is the
  /// number looked up, in reading order. Empty when the book has no hadith
  /// with that number.
  final List<int> matches;

  /// The one index to open, or null when there is nothing to open
  /// ([matches] is empty) or no single right answer (the number sits in
  /// more than one chapter, none of them the one being read) — the caller
  /// then lets the reader pick from [matches].
  final int? index;

  const HadithNumberTarget({required this.matches, required this.index});

  bool get isAmbiguous => index == null && matches.isNotEmpty;
}

/// Resolves [number] — the number the reader typed, i.e. the displayed
/// [Hadith.hadithNumber], never a 1-based position in the list — against
/// [hadiths], one whole book in reading order.
///
/// A hadith number is not unique within a book, so position alone can't
/// answer this:
///  * lettered variants share one number within a chapter (Sahih Muslim's
///    421a/421b/421c) — the first of them, the "a" narration, is opened;
///  * some collections restart numbering at each chapter (Muwatta Malik's
///    "1" exists in dozens of chapters), and Sahih Muslim repeats a number
///    across chapters for one deliberately repeated narration (715a-z spans
///    four chapters) — the chapter being read ([currentChapterId]) wins,
///    and if it doesn't carry the number either, one chapter holding every
///    match is still unambiguous; several are left for the reader to pick.
HadithNumberTarget resolveHadithNumber(
  List<Hadith> hadiths,
  int number, {
  required int currentChapterId,
}) {
  // The entries numbered [number] first; failing those, one it is joined
  // into — 3994 opens the 3993 the edition prints it with. A number that is
  // both (Muslim's "28، 728" beside 728's own entry) opens its own entry.
  var matches = <int>[
    for (var i = 0; i < hadiths.length; i++)
      if (hadiths[i].hadithNumber == number) i,
  ];
  if (matches.isEmpty) {
    matches = [
      for (var i = 0; i < hadiths.length; i++)
        if (hadiths[i].hasNumber(number)) i,
    ];
  }
  if (matches.isEmpty) {
    return const HadithNumberTarget(matches: [], index: null);
  }

  for (final i in matches) {
    if (hadiths[i].chapterId == currentChapterId) {
      return HadithNumberTarget(matches: matches, index: i);
    }
  }

  final chapterId = hadiths[matches.first].chapterId;
  final oneChapter = matches.every((i) => hadiths[i].chapterId == chapterId);
  return HadithNumberTarget(
    matches: matches,
    index: oneChapter ? matches.first : null,
  );
}
