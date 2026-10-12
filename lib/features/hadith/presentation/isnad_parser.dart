import '../domain/hadith.dart';

/// How one run of [IsnadSegment.text] should be coloured in [NarratorSpan] —
/// see that widget for the actual blue/red/black rendering.
enum IsnadSegmentType {
  /// A narrator in the chain of transmission (isnad), e.g. "الحميدي عبد
  /// الله بن الزبير" — coloured blue and tappable.
  narrator,

  /// The Companion (صحابي) the chain terminates at — recognised by the
  /// "رضي الله عنه/عنها/عنهم" honorific that always follows their name in
  /// these texts. Coloured red and tappable, same as [narrator].
  companion,

  /// Everything that isn't a coloured name: the connector verbs
  /// ("حدثنا"، "قال"، "عن"، "سمعت") holding the chain together, and the
  /// matn (the hadith's actual wording) once the chain ends. Both render
  /// identically — plain, untappable text — so they share one type rather
  /// than the four the isnad's own grammar would otherwise suggest.
  matn,
}

/// One coloured (or plain) run of a hadith's Arabic text, in reading order.
class IsnadSegment {
  final String text;
  final IsnadSegmentType type;

  const IsnadSegment(this.text, this.type);
}

/// Arabic combining marks (tashkeel/tanwin/etc.) that sit between base
/// letters in a fully-vocalized hadith text. [_stripDiacritics] removes them
/// before pattern matching, since none of the source text spells "حدثنا" or
/// "رضي الله عنه" without vowel marks scattered through it.
const _diacriticRanges = [
  [0x0610, 0x061A],
  [0x064B, 0x065F],
  [0x0670, 0x0670],
  [0x06D6, 0x06DC],
  [0x06DF, 0x06E8],
  [0x06EA, 0x06ED],
];

bool _isDiacritic(int codeUnit) {
  for (final range in _diacriticRanges) {
    if (codeUnit >= range[0] && codeUnit <= range[1]) return true;
  }
  return false;
}

/// [text] with every diacritic removed, plus a same-length-as-the-result map
/// back to each kept character's index in [text] — so a match found in the
/// stripped copy can still slice the original, diacritics and all.
(String stripped, List<int> toOriginal) _stripDiacritics(String text) {
  final buffer = StringBuffer();
  final map = <int>[];
  for (var i = 0; i < text.length; i++) {
    final unit = text.codeUnitAt(i);
    if (_isDiacritic(unit)) continue;
    buffer.writeCharCode(unit);
    map.add(i);
  }
  return (buffer.toString(), map);
}

/// An Arabic letter — used only to build a word-boundary lookaround, since
/// `\b`/`\w` in Dart's regex engine are ASCII-only even with `unicode: true`
/// and never match around Arabic script at all (confirmed by
/// `hadith_isnad_parser_test.dart`, which is why this isn't `\b`).
const _arabicLetter = r'[ء-يٰ-ۓ]';

/// The connector verbs that introduce the next link in a chain of
/// transmission — sampled across the Nine Books' own isnad phrasing (see
/// `tool/build_hadith_db.py`'s note on how `sanad_text` is split out).
/// Matched on the diacritic-stripped text, and only as a whole word (not
/// immediately touching another Arabic letter), so "عن" never matches
/// mid-word.
final RegExp _connectorPattern = RegExp(
  '(?<!$_arabicLetter)(حدثنا|حدثني|أخبرنا|أخبرني|سمعت|سمع|عن|قال|أنه|يقول)(?!$_arabicLetter)',
);

/// The honorific that marks a name as the Companion (صحابي) the chain ends
/// at, e.g. "عمر بن الخطاب رضي الله عنه" — spelled `رض[يى]` because the
/// bundled data itself spells it "رضى", with alef maksura (ى) rather than
/// yeh (ي); found by running this against real hadith text on a device
/// rather than only the hand-typed fixture in `hadith_isnad_parser_test.dart`,
/// which happened to use the yeh spelling and so never caught this.
///
/// Built by concatenating raw string pieces around `_arabicLetter` rather
/// than interpolating it into one literal — a `\s` sitting in the same
/// non-raw, interpolated string as `$_arabicLetter` silently lost its
/// backslash (a real bug this parser shipped with; see
/// `hadith_isnad_parser_test.dart`), so every whitespace escape here stays
/// inside its own raw string instead.
final RegExp _companionHonorific = RegExp(
  '${r'(?<!'}$_arabicLetter${r')رض[يى]\s*الله\s*عن(ه|ها|هما|هم)(?!'}$_arabicLetter${r')'}',
);

/// A name run implausible as a real narrator's name — the connector regex
/// misfired (ran into the matn, or two connectors landed back to back) — so
/// it's left as plain [IsnadSegmentType.matn] text rather than mis-coloured.
///
/// Generous on purpose: fully-vocalized Arabic carries roughly one
/// diacritic per letter, and the Companion's own name run routinely runs
/// long once the "رضي الله عنه" honorific and a trailing clause ("على
/// المنبر") are both still part of it — a real, correctly-split run, not a
/// misfire.
const _maxNarratorNameLength = 110;

/// Splits [sanad] — a hadith's chain-of-transmission text, already isolated
/// from the matn by the data pipeline (`Hadith.sanadText`) — into coloured
/// narrator/companion segments plus the connector text between them.
///
/// This is a heuristic over plain text, not a real parse of the isnad's
/// grammar: it finds each connector verb, takes the words after it up to the
/// next connector as that link's narrator, and calls it the Companion if the
/// "رضي الله عنه" honorific appears inside that run. Most chains in the
/// bundled data follow exactly this shape closely enough to read correctly;
/// an unusual phrasing just falls back to the whole run left uncoloured
/// rather than mis-attributing a name.
List<IsnadSegment> parseIsnad(String sanad) {
  if (sanad.trim().isEmpty) return const [];

  final (stripped, toOriginal) = _stripDiacritics(sanad);
  final connectors = _connectorPattern.allMatches(stripped).toList();
  if (connectors.isEmpty) {
    return [IsnadSegment(sanad, IsnadSegmentType.matn)];
  }

  // (start, end, type) ranges into `sanad`, built in order and then replayed
  // into segments with the untouched connector/punctuation text between them
  // filled in as plain runs.
  final ranges = <(int, int, IsnadSegmentType)>[];

  for (var i = 0; i < connectors.length; i++) {
    final nameStartStripped = connectors[i].end;
    final nameEndStripped = i + 1 < connectors.length
        ? connectors[i + 1].start
        : stripped.length;
    if (nameStartStripped >= nameEndStripped) continue;

    // Map the stripped-text window back to the original string, then trim
    // whitespace/punctuation in the *original* so the coloured span never
    // starts or ends mid-diacritic.
    final originalStart = toOriginal[nameStartStripped];
    final originalEnd = nameEndStripped < toOriginal.length
        ? toOriginal[nameEndStripped]
        : sanad.length;
    final slice = sanad.substring(originalStart, originalEnd);
    final name = slice.trim().replaceAll(RegExp(r'^[،:,]+|[،:,]+$'), '').trim();
    if (name.isEmpty || name.length > _maxNarratorNameLength) continue;

    // `name` is `slice` with only its edges trimmed away, so it's always
    // found intact inside `slice` — this is how the coloured range lines up
    // with exactly the text `name` was cleaned down to, rather than the
    // untrimmed `slice`.
    final offsetInSlice = slice.indexOf(name);
    final rangeStart = originalStart + offsetInSlice;
    final rangeEnd = rangeStart + name.length;
    final strippedName = _stripDiacritics(name).$1;
    final type = _companionHonorific.hasMatch(strippedName)
        ? IsnadSegmentType.companion
        : IsnadSegmentType.narrator;
    ranges.add((rangeStart, rangeEnd, type));
  }

  ranges.sort((a, b) => a.$1.compareTo(b.$1));

  final segments = <IsnadSegment>[];
  var cursor = 0;
  for (final (start, end, type) in ranges) {
    if (start < cursor) continue; // Overlapping match — keep the first.
    if (start > cursor) {
      segments.add(
        IsnadSegment(sanad.substring(cursor, start), IsnadSegmentType.matn),
      );
    }
    segments.add(IsnadSegment(sanad.substring(start, end), type));
    cursor = end;
  }
  if (cursor < sanad.length) {
    segments.add(IsnadSegment(sanad.substring(cursor), IsnadSegmentType.matn));
  }
  return segments;
}

/// The matn (متن) — the hadith's actual wording, as opposed to its isnad —
/// recovered from [Hadith.arabicText] by cutting off whatever
/// [Hadith.sanadText] already accounts for. Falls back to the whole text
/// when there is no isnad to cut (`sanadText == null`, e.g. Musnad Ahmad;
/// see `tool/build_hadith_db.py`).
String matnTextOf(Hadith hadith) {
  final sanad = hadith.sanadText;
  final full = hadith.arabicText;
  if (sanad == null) return full;

  final index = full.indexOf(sanad);
  if (index < 0) return full;

  var rest = full.substring(index + sanad.length).trim();
  // The sanad/matn cut lands right on the opening quote mark the matn is
  // wrapped in (see `_MATN_QUOTE_RE` in the build script) — strip it, and
  // its closing partner, rather than showing the quote marks as text.
  if (rest.startsWith('"')) rest = rest.substring(1);
  if (rest.endsWith('"')) rest = rest.substring(0, rest.length - 1);
  return rest.trim();
}

/// [hadith]'s isnad, coloured, followed by its matn as one final plain run —
/// what [NarratorSpan] renders end to end as the hadith's full Arabic text.
List<IsnadSegment> buildHadithSegments(Hadith hadith) {
  final sanad = hadith.sanadText;
  final matn = matnTextOf(hadith);
  return [
    if (sanad != null) ...parseIsnad(sanad),
    if (matn.isNotEmpty) IsnadSegment(matn, IsnadSegmentType.matn),
  ];
}
