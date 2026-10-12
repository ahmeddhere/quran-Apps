/// One word of the block the reader is reciting — its Mushaf spelling for
/// display, plus the plain letters [RecitationMatcher] aligns against.
class HifzWord {
  final int index;
  final String display;

  /// Letters only, variants folded — see [hifzLetters].
  final String letters;
  final int surah;
  final int ayah;

  /// Where the word sits on the Mushaf page: its `WordBbox.wordPosition`
  /// (1 = the ayah's first word). 0 for words with no box of their own —
  /// the basmala the Mushaf draws as a header line — which are never painted.
  final int position;

  /// The basmala the bundled text prepends to ayah 1 of every Surah but
  /// Al-Fatiha and At-Tawba: a reader may or may not recite it, so skipping it
  /// is never counted against them.
  final bool optional;

  const HifzWord({
    required this.index,
    required this.display,
    required this.letters,
    required this.surah,
    required this.ayah,
    this.position = 0,
    this.optional = false,
  });
}

enum HifzWordStatus {
  /// Recited and recognised.
  correct,

  /// Partly recognised — may be a slip, may be the model mishearing.
  unclear,

  /// Something else was recited in its place.
  wrong,

  /// Skipped over.
  missed,

  /// An optional word (the basmala) the reader left out.
  skippedOptional,

  /// The word being recited right now.
  current,

  /// Not reached yet.
  pending,
}

class HifzWordResult {
  final HifzWord word;
  final HifzWordStatus status;

  const HifzWordResult(this.word, this.status);
}

/// Letters only: drops harakat, Quranic marks, tatweel, hamza and anything
/// that is not an Arabic letter, and folds the letter variants the model and
/// the Mushaf spell differently (أ إ آ ٱ → ا, ى → ي, ة → ه, ؤ → و, ئ → ي).
///
/// Stricter than `ArabicText.normalize` (search), which keeps spaces and
/// hamza: alignment works on a bare letter stream.
String hifzLetters(String text) {
  final out = StringBuffer();
  for (final rune in text.runes) {
    final folded = _fold[rune] ?? rune;
    // ء (0x0621) and ـ (0x0640) sit inside the letter range but carry no
    // letter the model reliably reproduces.
    if (folded >= 0x0622 && folded <= 0x064A && folded != 0x0640) {
      out.writeCharCode(folded);
    }
  }
  return out.toString();
}

const Map<int, int> _fold = {
  0x0622: 0x0627, // آ
  0x0623: 0x0627, // أ
  0x0625: 0x0627, // إ
  0x0671: 0x0627, // ٱ
  0x0649: 0x064A, // ى
  0x0629: 0x0647, // ة
  0x0624: 0x0648, // ؤ
  0x0626: 0x064A, // ئ
};
