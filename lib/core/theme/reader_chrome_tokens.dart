/// Every colour, size, duration and curve the reader's two flat bars are
/// drawn from — the top bar ([ReaderTopBar]) and the bottom navigation bar
/// ([ReaderBottomNav]).
///
/// One file on purpose. The chrome's whole point is that the two bars read as
/// the same sheet at the head and foot of the page: the same paper, the same
/// hairline, the same gold. That only stays true if both bars measure
/// themselves against one set of constants, so nothing here is ever written
/// as a literal inside a `build` method.
library;

import 'package:flutter/material.dart';

import 'app_palette.dart';

/// Paper, ink and rule for the reader's chrome.
///
/// Resolved by [of] from the ambient brightness rather than registered as a
/// [ThemeExtension]: these values belong to one screen's chrome, not to the
/// app-wide palette, and `MushafColors` already owns the page itself.
@immutable
class ReaderChromeColors {
  /// The bar surface, drawn at [ReaderChromeSizes.capsuleOpacity] so the
  /// Mushaf page stays faintly readable underneath a bar that overlays it.
  final Color surface;

  /// The single hairline every bar carries on the edge facing the page — the
  /// bottom edge of the top bar, the top edge of the bottom bar. Already
  /// carries its own alpha, so no call site thins it further.
  final Color hairline;

  /// Icons and text in the top bar, and the inactive state of a bottom-nav
  /// destination. Carries its own alpha.
  final Color inactive;

  /// The one accent in the chrome: the selected destination, and nothing
  /// else. Gold stops meaning "selected" the moment a second control wears
  /// it, which is why the top bar's actions are all [inactive].
  final Color active;

  /// The 1px outline around the floating capsule.
  ///
  /// Deliberately heavier than [hairline]: a glass panel needs an edge to
  /// read as a pane rather than a smudge, and the usual advice for a light
  /// theme is that a barely-there white border is simply invisible on pale
  /// ground. This is the same ink as the rule, carried at enough alpha to
  /// survive being drawn over cream paper.
  final Color capsuleBorder;

  /// The light/dark switch's own track — a softer panel inside the glass, so
  /// the two little glyphs read as one control rather than two more icons in
  /// a row that already has several.
  final Color toggleTrack;

  const ReaderChromeColors({
    required this.surface,
    required this.hairline,
    required this.inactive,
    required this.active,
    required this.capsuleBorder,
    required this.toggleTrack,
  });

  /// Raised-paper capsules with a navy rule and slate glyphs, navy reserved
  /// for the selected destination — the app's own cards and navy accent,
  /// so the reader's chrome is the same system as every other screen.
  static const ReaderChromeColors light = ReaderChromeColors(
    surface: AppPalette.paperRaised,
    hairline: Color(0x1F010736),
    // Slate (#53566F) at 92%: clears 5:1 on raised paper for a 22dp glyph.
    inactive: Color(0xEB53566F),
    active: AppPalette.navy,
    capsuleBorder: Color(0x1F010736),
    toggleTrack: Color(0x0F010736),
  );

  /// At night the capsules are cards over the deep page, the glyphs the
  /// secondary text colour, and the selected destination gold.
  static const ReaderChromeColors dark = ReaderChromeColors(
    surface: AppPalette.nightCard,
    hairline: AppPalette.nightBorder,
    inactive: AppPalette.slateNight,
    active: AppPalette.gold,
    capsuleBorder: AppPalette.nightBorder,
    toggleTrack: Color(0x14F7F4EA),
  );

  /// The palette matching the theme in scope.
  static ReaderChromeColors of(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark ? dark : light;
}

/// Fixed measurements of the chrome.
class ReaderChromeSizes {
  const ReaderChromeSizes._();

  /// The gutter the floating capsule leaves on every side.
  ///
  /// A floating bar that touches the screen edge is not floating — it is a
  /// bar with rounded corners. The gap is what makes the page visibly pass
  /// *behind* it, which is the whole point of the glass.
  static const double capsuleMargin = 10;

  /// The capsule's own height. Its corner radius is exactly half this, which
  /// is what makes the ends true semicircles rather than "quite round".
  ///
  /// Just 4px past [topBarTapTarget] — the floor a thumb needs — rather than
  /// the roomier 52 an untrimmed pill reads as. Any slimmer and the 44dp
  /// button square starts touching the capsule's own edge.
  static const double capsuleHeight = 48;

  /// Breathing room between the capsule and the first line of the page.
  static const double capsuleGap = 8;

  /// Inset between the capsule's edge and the first control inside it.
  static const double capsulePadding = 5;

  /// Backdrop blur behind the capsule. The received range for frosted glass
  /// is 10–20; the low end of it, because this sits over Arabic script that
  /// should stay legible as it passes underneath rather than dissolving.
  static const double capsuleBlur = 14;

  /// The capsule's own translucency. Higher than the flat bar's because a
  /// blurred panel over dense text needs more paper behind the glyphs, not
  /// less, to clear the 4.5:1 the labels on it have to hold.
  static const double capsuleOpacity = 0.82;

  /// The light/dark switch: track height and the glyph.
  static const double toggleHeight = 32;
  static const double toggleIcon = 15;

  /// Glyph size for a top-bar action.
  static const double topBarIcon = 22;

  /// The square every top-bar action is centred in. Smaller than Material's
  /// 48 because four actions and a title have to share a phone's width, but
  /// still comfortably past the 44pt floor a thumb needs.
  static const double topBarTapTarget = 44;

  /// The bottom capsule's own height. Only the active destination stacks a
  /// label under its icon — every other one is a bare glyph — so the bar no
  /// longer needs to reserve label height across the board, and sits closer
  /// to the top bar's own [capsuleHeight] than the label-everywhere design
  /// this replaced. Still tall enough for that one labelled destination's own
  /// icon-pill-gap-label stack (about 47dp) to clear the bar's own vertical
  /// padding without clipping — trimming past this reliably overflowed it by
  /// a few pixels once a destination was selected on every screen, Quran's
  /// own included.
  static const double bottomCapsuleHeight = 56;

  /// Gap between the floating audio mini player and the nav capsule beneath
  /// it, so the two read as separate surfaces rather than one fused panel.
  static const double playerNavGap = 10;

  /// Glyph size for a destination. A step larger than a top-bar action: the
  /// bottom bar is the app's map, the top bar its tools.
  static const double bottomNavIcon = 24;

  /// Label size for the selected destination, set inline beside its glyph
  /// inside the pill, in logical pixels before text scaling.
  static const double bottomNavLabel = 13;

  /// Between the selected destination's glyph and its inline label.
  static const double bottomNavLabelGap = 6;

  /// Height of the selected destination's pill — icon and label side by
  /// side — leaving the capsule's padding clear above and below it.
  static const double navPillHeight = 40;
}

/// The chrome's one motion: both bars sliding out of and back into frame
/// together.
class ReaderChromeMotion {
  const ReaderChromeMotion._();

  /// Short enough that a bar leaving never delays the page, long enough that
  /// it reads as the bar moving rather than blinking out.
  static const Duration slide = Duration(milliseconds: 180);

  static const Curve slideCurve = Curves.easeOut;

  /// Fully out of frame, in the direction that takes each bar off its own
  /// edge of the screen.
  static const Offset hiddenUp = Offset(0, -1);
  static const Offset hiddenDown = Offset(0, 1);
  static const Offset shown = Offset.zero;
}
