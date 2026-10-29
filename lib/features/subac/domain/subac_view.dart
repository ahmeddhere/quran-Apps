import 'package:flutter/foundation.dart';

import '../../audio/domain/ayah_position.dart';
import '../../hifz/domain/hifz_lesson.dart';
import '../../hifz/domain/hifz_word.dart';

/// What the reader's page asks of a running Subac: which ayahs to cover,
/// which words of the one being recited still hide, how they are going, and
/// which ayah to follow. A solo session (`SubacController`) and a group one
/// (`GroupSubacController`) both answer it, so the curtain, the word covers
/// and the rings work the same for either.
abstract interface class SubacView implements Listenable {
  bool get isActive;

  /// Whether the session listens, so its [marks] and [grades] are shown.
  bool get aiActive;

  /// The ayah in play, for the page to follow. Null outside a session.
  AyahPosition? get currentAyah;

  bool isInRange(int surah, int ayah);

  bool isRevealed(int surah, int ayah);

  Set<int>? hiddenWordsOf(int surah, int ayah);

  /// Coloured words, keyed by `(surah, ayah, wordPosition)`.
  Map<(int, int, int), HifzWordStatus> get marks;

  /// The ring round each ayah done with, keyed by `(surah, ayah)`.
  Map<(int, int), HifzAyahGrade> get grades;
}
