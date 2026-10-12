import 'package:flutter/material.dart';

import 'app_palette.dart';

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

  /// The app's cream paper page, with the
  /// reader's bar and the Juz' band as the two parchment steps the sheet's own
  /// fills use.
  static const MushafColors light = MushafColors(
    pageBackground: AppPalette.mushafPage,
    pageInk: AppPalette.mushafInk,
    readerBar: AppPalette.mistHigh,
    onReaderBar: AppPalette.ink,
    juzBand: AppPalette.mist,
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
    // The page's script at ~44% — legible in the interlinear gap, plainly
    // quieter than the full-strength Quran text above it.
    noteInk: Color(0x700B0E26),
  );

  /// At night the page is the app's own deep-navy background with the warm
  /// off-white script: 17.7:1, comfortable rather than glaring, and never
  /// pure black under pure white.
  static const MushafColors dark = MushafColors(
    pageBackground: AppPalette.mushafPageNight,
    pageInk: AppPalette.mushafInkNight,
    readerBar: AppPalette.nightElevated,
    onReaderBar: AppPalette.inkNight,
    juzBand: AppPalette.nightCard,
    // The active navy rather than white: present as a rule (2.8:1) without
    // a bright stripe down the spine of a dark page.
    bindingRule: AppPalette.activeNavy,
    // The selected ayah wears the gold accent — the one place on the page
    // gold appears, so a selection is unmistakable.
    ayahHighlight: Color(0x40D6B85A),
    // The ayah being recited: the active navy, clearly a different mark
    // from the gold selection when both land on one ayah.
    playingHighlight: Color(0x8C4A568F),
    tagHighlight: Color(0x26B9BDCC),
    subacUserHighlight: Color(0x5566BB6A),
    noteInk: Color(0x8CF7F4EA),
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
