import 'package:flutter/material.dart';

import '../../../core/theme/app_palette.dart';

/// Page, ink and accent for the Hadith reader — the same navy-and-white
/// system `ReaderChromeColors` draws the Mushaf reader's own bars from, so this screen reads as part of the same app rather than a
/// second palette pasted in. Resolved from brightness like that class,
/// rather than a [ThemeExtension]: this is one screen's own look, not the
/// app-wide [ColorScheme].
@immutable
class HadithReaderColors {
  /// The reader's page background and the bottom sheet's button colour, in
  /// reverse — see [surface]/[buttonFill] below.
  final Color surface;
  final Color onSurface;
  final Color onSurfaceMuted;

  /// The full-width action buttons in [HadithBottomSheet].
  final Color buttonFill;
  final Color onButtonFill;

  /// The bottom nav's selected destination.
  final Color accent;

  /// A narrator in the chain of transmission — see [IsnadSegmentType.narrator].
  final Color narrator;

  /// The Companion the chain ends at — see [IsnadSegmentType.companion].
  final Color companion;

  /// A rare word (غريب) in the hadith text — tappable for its meaning.
  final Color gharib;

  /// A pill-shaped row on the فهرس الكتاب screen — a step off [surface] so
  /// each chapter reads as its own rounded card rather than a bare list row.
  final Color chipFill;
  final Color onChipFill;

  const HadithReaderColors({
    required this.surface,
    required this.onSurface,
    required this.onSurfaceMuted,
    required this.buttonFill,
    required this.onButtonFill,
    required this.accent,
    required this.narrator,
    required this.companion,
    required this.gharib,
    required this.chipFill,
    required this.onChipFill,
  });

  /// Every value is a role of the app's own navy-and-paper system: a cream
  /// page, navy ink and actions, mist pills. Moving between the Mushaf, a
  /// hadith and any list never changes the colour of the sheet.
  static const HadithReaderColors light = HadithReaderColors(
    surface: AppPalette.mushafPage,
    onSurface: AppPalette.ink,
    onSurfaceMuted: AppPalette.slate,
    buttonFill: AppPalette.navy,
    onButtonFill: AppPalette.white,
    accent: AppPalette.navy,
    narrator: AppPalette.narrator,
    companion: AppPalette.companion,
    gharib: AppPalette.gharib,
    chipFill: AppPalette.mist,
    onChipFill: AppPalette.ink,
  );

  static const HadithReaderColors dark = HadithReaderColors(
    surface: AppPalette.nightBackground,
    onSurface: AppPalette.inkNight,
    onSurfaceMuted: AppPalette.slateNight,
    buttonFill: AppPalette.activeNavy,
    onButtonFill: AppPalette.inkNight,
    accent: AppPalette.gold,
    narrator: AppPalette.narratorNight,
    companion: AppPalette.companionNight,
    gharib: AppPalette.gharibNight,
    chipFill: AppPalette.nightCard,
    onChipFill: AppPalette.inkNight,
  );

  static HadithReaderColors of(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark ? dark : light;
}
