import 'package:flutter/material.dart';

/// The spacing scale. Every gap and inset in the app is one of these, so
/// rhythm stays consistent between a list row, a dialog and the reader's
/// chrome instead of being re-invented per widget.
///
/// The steps are a 4dp grid: 4, 8, 12, 16, 20, 24, 32.
class AppSpacing {
  const AppSpacing._();

  static const double xs = 4;
  static const double sm = 8;
  static const double md = 12;
  static const double lg = 16;
  static const double xl = 20;
  static const double xxl = 24;
  static const double xxxl = 32;
}

/// Corner radii. Three steps only — anything that needs a fourth is usually a
/// sign the surface belongs to one of these categories already.
class AppRadius {
  const AppRadius._();

  /// Chips, badges, menus, buttons and fields.
  static const double sm = 8;

  /// Cards and panels that carry content.
  static const double md = 12;

  /// Large surfaces, e.g. the continue-reading card.
  static const double lg = 16;

  /// Sheets, which meet the screen edge and need a wider curve to read as a
  /// sheet rather than as a card that happens to be at the bottom.
  static const double xl = 24;

  static const BorderRadius small = BorderRadius.all(Radius.circular(sm));
  static const BorderRadius medium = BorderRadius.all(Radius.circular(md));
  static const BorderRadius large = BorderRadius.all(Radius.circular(lg));

  /// Fully rounded ends — chips, count badges, a speed pill — whatever their
  /// height, so none of them needs its own half-height literal.
  static const BorderRadius pill = BorderRadius.all(Radius.circular(999));

  /// Top corners only — a sheet's bottom edge is off-screen.
  static const BorderRadius sheet = BorderRadius.vertical(
    top: Radius.circular(xl),
  );
}

/// Fixed sizes that carry a rule with them, so the rule is stated once.
class AppSizes {
  const AppSizes._();

  /// Smallest square a finger hits reliably (Material spec, WCAG 2.5.5).
  static const double minTapTarget = 48;

  /// Height every Surah row clears, giving the 114-row list an even rhythm.
  static const double indexRowHeight = 64;

  /// The numeral chip in front of an index row.
  static const double badge = 36;

  /// The reader's progress hairline under the top bar.
  static const double hairline = 2;

  /// The circular language/edition badge in front of a translation row — one
  /// step larger than [badge] because it carries up to three letters.
  static const double editionBadge = 40;

  /// Stroke of an inline (button- or row-sized) progress spinner.
  static const double inlineSpinnerStroke = 2.5;

  /// Edge length of an inline progress spinner.
  static const double inlineSpinner = 20;
}

/// Alphas for the washes and state layers drawn over a surface, so a
/// "selected" tint means the same strength everywhere it appears.
///
/// The Material state-layer values (hover/focus/pressed/disabled) are M3's
/// own; the washes are this app's tinted-tile strengths.
class AppOpacity {
  const AppOpacity._();

  static const double hover = 0.08;
  static const double focus = 0.10;
  static const double pressed = 0.10;

  /// Disabled content (text and icons) — M3's 38%.
  static const double disabled = 0.38;

  /// Disabled containers — M3's 12%.
  static const double disabledContainer = 0.12;

  /// A neutral fill behind a quiet chip or the empty-state glyph.
  static const double subtleFill = 0.06;

  /// An accent wash behind a badge or icon tile, light / dark. Dark needs
  /// more of the hue to read against a near-black ground.
  static const double accentWashLight = 0.10;
  static const double accentWashDark = 0.18;

  /// The same wash, stepped up for a selected row.
  static const double accentWashSelectedLight = 0.18;
  static const double accentWashSelectedDark = 0.26;

  /// The accent wash for the theme in scope.
  static double accentWash(BuildContext context, {bool selected = false}) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    if (selected) {
      return dark ? accentWashSelectedDark : accentWashSelectedLight;
    }
    return dark ? accentWashDark : accentWashLight;
  }
}

/// Icon glyph sizes by role, so nothing outside the reader's own chrome
/// picks an arbitrary size. The reader's top bar and bottom nav have their
/// own calibrated constants in `ReaderChromeSizes` and are not covered here.
class AppIconSize {
  const AppIconSize._();

  /// Standalone app-bar / top-bar action buttons across ordinary screens
  /// (settings, sessions, tools, search, etc).
  static const double appBar = 24;

  /// The primary media-control button (e.g. the mini player's play/pause).
  static const double playerPrimary = 38;

  /// Secondary media-control icons (skip, stop, speed) beside a primary one.
  static const double player = 22;

  /// Leading/inline icons in list rows, chips, and inline row content.
  static const double listInline = 20;

  /// Small secondary icons inside dialogs, sheets, and compact IconButtons
  /// (close buttons, trailing action icons, small badges).
  static const double small = 18;
}

/// Durations and curves for the whole app.
///
/// The durations follow one rule: a UI animation the reader sees repeatedly
/// stays under 300ms, and the shorter it is the more responsive the app feels.
/// The curves are deliberately stronger than Flutter's stock [Curves.easeOut],
/// which is too gentle to read as intentional at these durations.
class AppMotion {
  const AppMotion._();

  /// Press feedback and icon state swaps — fast enough to feel instant.
  static const Duration press = Duration(milliseconds: 120);

  /// Menus and small popovers.
  static const Duration fast = Duration(milliseconds: 160);

  /// Panels, dropdowns, dialog content changes.
  static const Duration standard = Duration(milliseconds: 220);

  /// Page turns and theme changes — the longest anything gets.
  static const Duration slow = Duration(milliseconds: 280);

  /// A route arriving. Longer than [slow] because a whole screen travels,
  /// but a good deal under Material's 450ms default: a reader moving between
  /// a list and its detail does it dozens of times a session.
  static const Duration route = Duration(milliseconds: 320);

  /// A route leaving (back). Shorter than [route]: going back is a request to
  /// be somewhere already known, and should get there sooner.
  static const Duration routeReverse = Duration(milliseconds: 260);

  /// Material's emphasized curve: a fast start, a long settle. Used for whole
  /// screens, where [enter]'s abrupt start reads as a jolt.
  static const Curve emphasized = Curves.easeInOutCubicEmphasized;

  /// The stagger between consecutive rows of a list as it first appears.
  static const Duration stagger = Duration(milliseconds: 40);

  /// The latest any staggered row may start, however far down it is.
  static const Duration staggerCap = Duration(milliseconds: 160);

  /// The staggered start of row [index], capped at [staggerCap].
  static Duration staggerDelay(int index) {
    final ms = stagger.inMilliseconds * index;
    return Duration(milliseconds: ms.clamp(0, staggerCap.inMilliseconds));
  }

  /// Strong ease-out. Starts fast, so the reader sees movement on the frame
  /// they acted. Used for anything entering or being driven by a tap.
  static const Curve enter = Cubic(0.23, 1, 0.32, 1);

  /// Exits use the same ease-out shape at a shorter duration rather than an
  /// ease-in: an element that starts slowly on the way out reads as lag.
  static const Curve exit = Curves.easeOutCubic;

  /// [value], or [Duration.zero] when the platform asks for reduced motion.
  ///
  /// Reduced motion means *no movement*, not a broken app — every call site
  /// still ends in the same final state, it simply arrives there at once.
  static Duration duration(BuildContext context, Duration value) =>
      MediaQuery.disableAnimationsOf(context) ? Duration.zero : value;
}
