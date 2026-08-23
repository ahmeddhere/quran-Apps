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

  /// Juz' bands carry one line, so they sit a step below a Surah row while
  /// still clearing [minTapTarget].
  static const double bandRowHeight = 56;

  /// The numeral chip in front of an index row.
  static const double badge = 36;

  /// The reader's progress hairline under the top bar.
  static const double hairline = 2;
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
