import 'package:flutter/material.dart';

/// Mushaf-specific colours that have no counterpart in Material's
/// [ColorScheme] — the paper behind a page, the reader's grey bar, the Juz'
/// separator bands.
///
/// Registered as a [ThemeExtension] on both themes so widgets resolve them
/// from the active theme rather than each branching on [Brightness]
/// themselves.
@immutable
class MushafColors extends ThemeExtension<MushafColors> {
  /// Paper shown behind every Mushaf page.
  final Color pageBackground;

  /// Ink the Mushaf's own script is painted in.
  ///
  /// The renderer hands the app a page of black glyphs on a transparent
  /// ground (see `QuranPageImage`), so the script's colour is a decision the
  /// theme makes rather than one baked into a picture — which is why the dark
  /// page is genuinely dark rather than a white sheet with a filter over it.
  final Color pageInk;

  /// The reader's top bar, reused as the surface of the menu that drops
  /// out of it.
  final Color readerBar;

  /// Icons and text drawn on [readerBar].
  final Color onReaderBar;

  /// Background of the Juz' separator rows in the index.
  final Color juzBand;

  /// Ink of the binding rule ruled down the spine edge of a page — a single
  /// line on the left page of a facing pair, a filled bar on the right. See
  /// `MushafBindingRules`.
  ///
  /// Flat black/white rather than a warm paper tone, and opaque on purpose:
  /// thinning it with an alpha, as the list divider once was, is what makes a
  /// rule stop reading as a rule at all.
  final Color bindingRule;

  /// Wash painted behind an ayah selected by touching and holding it.
  ///
  /// Carries its own alpha already baked in (unlike [bindingRule]) rather
  /// than being thinned where it is drawn, so every call site paints the same
  /// mark regardless of what else is layered under it.
  final Color ayahHighlight;

  /// Wash painted behind the ayah currently sounding from EveryAyah playback.
  ///
  /// A distinct hue from [ayahHighlight] — a live, moving mark that means
  /// something different from a momentary touch selection, and has to stay
  /// tellable apart from it on a page where both happen to land on the same
  /// ayah.
  final Color playingHighlight;

  /// Wash painted behind every ayah carrying at least one tag, as one strip
  /// per line rather than per word — see `AyahHighlightLayer`'s own painter.
  ///
  /// Neutral grey rather than a hue of its own: unlike [ayahHighlight] and
  /// [playingHighlight], a tag is a personal filing mark with no meaning of
  /// its own to signal in colour, so it reads as a quiet backdrop rather than
  /// competing with the marks that carry one.
  final Color tagHighlight;

  /// Wash painted behind the ayah it is the reader's own turn to recite
  /// during a Subac (alternating recitation) session — a "your turn" mark,
  /// distinct from [playingHighlight]'s "the reciter is here". A calm green,
  /// clear of the reciter's blue and the selection's gold.
  final Color subacUserHighlight;

  /// Ink of a reader's interlinear word note and the small V that points it at
  /// its word — see `WordNotesLayer`.
  ///
  /// The page's own [pageInk] carried at a low alpha on purpose: a pencilled
  /// reminder between the lines should read as fainter than the script it sits
  /// above, never competing with it for the eye.
  final Color noteInk;

  const MushafColors({
    required this.pageBackground,
    required this.pageInk,
    required this.readerBar,
    required this.onReaderBar,
    required this.juzBand,
    required this.bindingRule,
    required this.ayahHighlight,
    required this.playingHighlight,
    required this.tagHighlight,
    required this.subacUserHighlight,
    required this.noteInk,
  });

  /// Warm neutrals, one family with the cream scaffold: the Juz' band sits one
  /// step below it and the reader bar two, so chrome, band and paper read as
  /// the same sheet at three depths rather than as a cream app with a grey bar
  /// bolted on.
  ///
  static const MushafColors light = MushafColors(
    pageBackground: Color(0xFFF5F2E3),
    pageInk: Colors.black,
    readerBar: Color(0xFFE7E2D7),
    onReaderBar: Colors.black87,
    juzBand: Color(0xFFEFEBE1),
    bindingRule: Colors.black,
    // Warm gold, the family the reader bar and Juz' band already read as
    // paper — a mark that reads as ink laid on the page rather than a UI
    // selection colour borrowed from elsewhere in the app.
    ayahHighlight: Color(0x40C89B3C),
    // A blue, clear of the selection's warm gold — the two hues this page's
    // highlight washes can ever be at once.
    playingHighlight: Color(0x401E88E5),
    // Neutral grey, thinned well below the others (0x2E against their 0x40):
    // this one can cover many ayahs across a page at once and has to stay a
    // quiet backdrop rather than compete with them.
    tagHighlight: Color(0x2E808080),
    // A calm green, the same weight as the selection and reciter washes.
    subacUserHighlight: Color(0x3843A047),
    // Black script at ~44% — legible in the interlinear gap, plainly quieter
    // than the full-strength Quran text above it.
    noteInk: Color(0x70000000),
  );

  /// [pageInk] stops short of pure white on purpose: script at the full
  /// inversion of black lands around 19:1 against this ground, which glares
  /// over a long session. This still clears WCAG AAA by a wide margin.
  ///
  /// [bindingRule] is white rather than black here — black ink on a
  /// near-black page would simply disappear.
  static const MushafColors dark = MushafColors(
    pageBackground: Color(0xFF121212),
    pageInk: Color(0xFFE8E8E8),
    readerBar: Color(0xFF2B2B2B),
    onReaderBar: Colors.white,
    juzBand: Color(0xFF252525),
    bindingRule: Colors.white,
    // A touch stronger than [light]'s: the softened, lower-contrast script
    // (see [pageInk]) needs more of the wash to read clearly against it.
    ayahHighlight: Color(0x59D9AE4E),
    playingHighlight: Color(0x5942A5F5),
    tagHighlight: Color(0x40A0A0A0),
    // A touch stronger than [light]'s, matching the other washes' dark-mode
    // lift against the softened script.
    subacUserHighlight: Color(0x5566BB6A),
    // The softened light script (see [pageInk]) at ~55% — the dark-mode lift
    // the washes above also take, so the note stays readable without matching
    // the Quran text's contrast.
    noteInk: Color(0x8CE8E8E8),
  );

  /// The palette registered on the theme in scope.
  ///
  /// Falls back to the pair matching the ambient brightness, so a widget still
  /// renders correctly under a bare [ThemeData] that never registered the
  /// extension.
  static MushafColors of(BuildContext context) {
    final theme = Theme.of(context);
    return theme.extension<MushafColors>() ??
        (theme.brightness == Brightness.dark ? dark : light);
  }

  @override
  MushafColors copyWith({
    Color? pageBackground,
    Color? pageInk,
    Color? readerBar,
    Color? onReaderBar,
    Color? juzBand,
    Color? bindingRule,
    Color? ayahHighlight,
    Color? playingHighlight,
    Color? tagHighlight,
    Color? subacUserHighlight,
    Color? noteInk,
  }) {
    return MushafColors(
      pageBackground: pageBackground ?? this.pageBackground,
      pageInk: pageInk ?? this.pageInk,
      readerBar: readerBar ?? this.readerBar,
      onReaderBar: onReaderBar ?? this.onReaderBar,
      juzBand: juzBand ?? this.juzBand,
      bindingRule: bindingRule ?? this.bindingRule,
      ayahHighlight: ayahHighlight ?? this.ayahHighlight,
      playingHighlight: playingHighlight ?? this.playingHighlight,
      tagHighlight: tagHighlight ?? this.tagHighlight,
      subacUserHighlight: subacUserHighlight ?? this.subacUserHighlight,
      noteInk: noteInk ?? this.noteInk,
    );
  }

  @override
  MushafColors lerp(covariant MushafColors? other, double t) {
    if (other == null) return this;
    return MushafColors(
      pageBackground: Color.lerp(pageBackground, other.pageBackground, t)!,
      pageInk: Color.lerp(pageInk, other.pageInk, t)!,
      readerBar: Color.lerp(readerBar, other.readerBar, t)!,
      onReaderBar: Color.lerp(onReaderBar, other.onReaderBar, t)!,
      juzBand: Color.lerp(juzBand, other.juzBand, t)!,
      bindingRule: Color.lerp(bindingRule, other.bindingRule, t)!,
      ayahHighlight: Color.lerp(ayahHighlight, other.ayahHighlight, t)!,
      playingHighlight: Color.lerp(
        playingHighlight,
        other.playingHighlight,
        t,
      )!,
      tagHighlight: Color.lerp(tagHighlight, other.tagHighlight, t)!,
      subacUserHighlight: Color.lerp(
        subacUserHighlight,
        other.subacUserHighlight,
        t,
      )!,
      noteInk: Color.lerp(noteInk, other.noteInk, t)!,
    );
  }
}
