import 'package:flutter/material.dart';
import 'package:flutter_remix/flutter_remix.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../../../../core/theme/app_tokens.dart';
import '../../../../core/theme/reader_chrome_tokens.dart';
import '../../../../core/widgets/nav_pill.dart';
import '../../../../l10n/l10n.dart';
import 'reader_glass_capsule.dart';

/// An unselected destination's own ink — the chrome's muted
/// [ReaderChromeColors.inactive] rather than the top bar's flat full-strength
/// ink, so the bar reads as "one destination is active" instead of "every
/// destination is the same weight and one happens to be green."
///
/// It used to be a fixed mid grey in both themes, which measured about
/// 2.5:1 on the light bar's cream — under the 3:1 an icon has to hold. The
/// chrome's own ink is warm like the paper it sits on and is held to that
/// floor by `test/theme_contrast_test.dart`.
Color _mutedInk(BuildContext context) =>
    ReaderChromeColors.of(context).inactive;

/// Where the bottom bar can take the reader.
///
/// Five, in the order they're declared and drawn: the Mushaf, Fiqh al-Shafi'i, the
/// tool catalogue, saved reading Sessions, and Hadith — Tools sits in the
/// middle slot as the one destination reached about as often as either
/// neighbour, rather than pinned to an edge. Audio's own controls live in
/// the floating mini player rather than a nav slot now that it has one;
/// Surahs/Juz already open from the top bar's own index menu
/// ([ReaderTopBar.onMenu]); Settings is a row inside [ReaderDestination.tools]
/// rather than a slot of its own, and also still one tap away from the top
/// bar itself ([ReaderTopBar.onSettings]).
enum ReaderDestination {
  /// The Mushaf itself — the screen the bar is drawn on, and so the selected
  /// destination for as long as the reader is reading.
  quran(
    // The app's own launcher mark, not a glyph — a cropped, downscaled copy
    // of `icon_foreground.png` (the launcher's transparent-background layer)
    // kept as its own small asset rather than bundling the 1024×1024
    // launcher source itself. Drawn flat black on the bar's own transparent
    // glass rather than the launcher's black badge behind it, so it sits on
    // the bar the way every other destination's glyph does instead of
    // carrying its own opaque tile.
    appIconAsset: 'assets/icon/quran-mark.png',
  ),

  /// Fiqh al-Shafi'i — the curriculum's levels and their books, see
  /// `FiqhScreen`.
  fiqh(icon: FlutterRemix.quill_pen_line),

  /// Maktabada, the Library — Duruus, Muxaadaraat and Adawaat (the tool
  /// catalogue) plus the day's reminder, see `ToolsScreen`. One destination
  /// rather than a slot per tool, which is what this bar had room for only
  /// as long as the app had few enough tools to count on one hand.
  tools(svgAsset: 'assets/icon/layout-dashboard.svg'),

  /// Saved reading positions — see `ReadingSessionsScreen`.
  sessions(
    // stack_fill: the closest the icon font has to a "layers" mark — each
    // saved session is its own stacked reading position, the way one layer
    // sits behind another.
    icon: FlutterRemix.stack_fill,
  ),

  /// The Hadith collections — see `HadithScreen`. A closed book: each of the
  /// Nine Books is a collection to open, not a quote.
  hadith(icon: FlutterRemix.book_line);

  /// The one word shown under the selected destination.
  String label(AppLocalizations l10n) => switch (this) {
    ReaderDestination.quran => l10n.appTitle,
    ReaderDestination.fiqh => l10n.fiqhNavLabel,
    ReaderDestination.tools => l10n.libraryTitle,
    ReaderDestination.sessions => l10n.commonSessions,
    ReaderDestination.hadith => l10n.commonHadith,
  };

  /// The glyph, from the app's icon font. Exactly one of [icon] and
  /// [svgAsset] is given — the same rule [ReaderBarButton] draws the top
  /// bar's own glyphs by.
  final IconData? icon;

  /// The glyph, as one of the app's own SVGs under `assets/icon/` — preferred
  /// over [icon] wherever such an asset already exists, so the two bars draw
  /// from the same set of hand-drawn glyphs rather than mixing in an icon
  /// font's.
  final String? svgAsset;

  /// The app's own launcher icon, as a small raster asset — for [quran]
  /// alone. Unlike [icon]/[svgAsset], always tinted the flat full-strength ink rather than
  /// [_mutedInk]/primary: it is the app's own mark, not a state indicator,
  /// so it keeps one fixed colour whether selected or not.
  final String? appIconAsset;

  /// What a screen reader announces. The visible [label] is one word because
  /// it has 11sp and a fifth of the screen to live in; the spoken label has
  /// no such budget and can say what the destination is.
  String semanticLabel(AppLocalizations l10n) => switch (this) {
    ReaderDestination.quran => l10n.navQuranSemantic,
    ReaderDestination.fiqh => l10n.navFiqhSemantic,
    ReaderDestination.tools => l10n.navToolsSemantic,
    ReaderDestination.sessions => l10n.navSessionsSemantic,
    ReaderDestination.hadith => l10n.navHadithSemantic,
  };

  const ReaderDestination({this.icon, this.svgAsset, this.appIconAsset})
    : assert(
        (icon == null ? 0 : 1) +
                (svgAsset == null ? 0 : 1) +
                (appIconAsset == null ? 0 : 1) ==
            1,
        'Give exactly one of icon, svgAsset or appIconAsset.',
      );
}

/// The reader's bottom navigation bar: the same floating glass capsule the
/// top bar is — see [ReaderGlassCapsule] — with only the active destination
/// labelled, its icon and label side by side in a pill (see [NavPillRow]);
/// every other destination is a bare icon.
///
/// Not a [NavigationBar]. Material 3's bar insists on an indicator animation
/// that resizes itself and an 80dp height that a reading screen cannot
/// spare. Here selection is the chrome's accent — a soft pill holding the
/// icon and its label inline — against a muted, icon-only mark for every
/// other destination; the pill's cell eases wider as the selection moves. Showing a label only where it matters, rather than under
/// every glyph, is what lets [ReaderChromeSizes.bottomCapsuleHeight] sit as
/// close to the top bar's own height as it does.
///
/// Reads in the *interface language's* direction (see
/// [AppLocalizationsContext.interfaceDirection]) rather than the ambient
/// [Directionality]: it is the one bar shared across the Mushaf, Fiqh,
/// Tools, Sessions and Hadith destinations, and it has to read the same way
/// on all five — right-to-left together in Arabic, left-to-right together in
/// Somali and English — or switching between them makes the destinations
/// appear to swap sides. The Hadith screen's own body sets its own fixed
/// right-to-left [Directionality] regardless of interface language (it's
/// Arabic religious text), which is exactly the ambient direction this bar
/// would otherwise wrongly inherit there.
class ReaderBottomNav extends StatelessWidget {
  /// False slides the bar down and out of frame.
  final bool visible;

  /// The destination that turns primary green, or null while none applies.
  ///
  /// Most destinations open somewhere else and leave the reader as it was,
  /// so tapping one is not "switching tabs" the way a [NavigationBar] would
  /// read it — selection here marks *state*, not position: whichever screen
  /// the reader is actually standing on (Tools, Settings) while it's open,
  /// and otherwise nothing.
  final ReaderDestination? selected;
  final ValueChanged<ReaderDestination> onSelected;

  const ReaderBottomNav({
    super.key,
    required this.visible,
    required this.selected,
    required this.onSelected,
  });

  /// The band at the foot of the screen the bar needs — what a caller must
  /// leave clear above it.
  ///
  /// The capsule, the gap below it to the gesture inset, and the inset
  /// itself — the mirror of [ReaderTopBar.heightOf].
  static double heightOf(BuildContext context) =>
      ReaderChromeSizes.capsuleMargin +
      ReaderChromeSizes.bottomCapsuleHeight +
      ReaderChromeSizes.capsuleMargin +
      MediaQuery.viewPaddingOf(context).bottom;

  @override
  Widget build(BuildContext context) {
    final colors = ReaderChromeColors.of(context);
    final bottomInset = MediaQuery.viewPaddingOf(context).bottom;

    // See the class doc: this bar reads in the interface language's own
    // direction, whatever direction the screen it's drawn on is in.
    return Directionality(
      textDirection: context.interfaceDirection,
      child: AnimatedSlide(
        offset: visible
            ? ReaderChromeMotion.shown
            : ReaderChromeMotion.hiddenDown,
        duration: AppMotion.duration(context, ReaderChromeMotion.slide),
        curve: ReaderChromeMotion.slideCurve,
        child: IgnorePointer(
          ignoring: !visible,
          child: Padding(
            padding: EdgeInsets.only(
              left: ReaderChromeSizes.capsuleMargin,
              right: ReaderChromeSizes.capsuleMargin,
              bottom: bottomInset + ReaderChromeSizes.capsuleMargin,
            ),
            child: ReaderGlassCapsule(
              colors: colors,
              height: ReaderChromeSizes.bottomCapsuleHeight,
              child: NavPillRow(
                count: ReaderDestination.values.length,
                selectedIndex: selected?.index,
                itemBuilder: (context, index) {
                  final destination = ReaderDestination.values[index];
                  return _Destination(
                    destination: destination,
                    isSelected: destination == selected,
                    onTap: () => onSelected(destination),
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Destination extends StatelessWidget {
  final ReaderDestination destination;
  final bool isSelected;
  final VoidCallback onTap;

  const _Destination({
    required this.destination,
    required this.isSelected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    // The chrome's selection accent — navy by day, gold at night — marks
    // the selected destination, with a soft pill of the same colour behind
    // its icon; every other destination stays a muted, equal-weight ink.
    final primary = ReaderChromeColors.of(context).active;
    final ink = isSelected ? primary : _mutedInk(context);

    final appIconAsset = destination.appIconAsset;
    final svgAsset = destination.svgAsset;
    final Widget glyph;
    if (appIconAsset != null) {
      // Flat full-strength ink, not tinted to [ink] — the app's own mark
      // keeps one colour rather than switching with selection, the same way
      // a launcher icon itself never changes colour. The scheme's ink rather
      // than fixed black, which vanished against the dark bar. Transparent everywhere
      // outside the calligraphy itself (see the asset's own note), so
      // nothing behind it reads as a background.
      glyph = Image.asset(
        appIconAsset,
        width: ReaderChromeSizes.bottomNavIcon,
        height: ReaderChromeSizes.bottomNavIcon,
        color: Theme.of(context).colorScheme.onSurface,
        colorBlendMode: BlendMode.srcIn,
      );
    } else if (svgAsset != null) {
      glyph = SvgPicture.asset(
        svgAsset,
        width: ReaderChromeSizes.bottomNavIcon,
        height: ReaderChromeSizes.bottomNavIcon,
        colorFilter: ColorFilter.mode(ink, BlendMode.srcIn),
      );
    } else {
      glyph = Icon(
        destination.icon,
        size: ReaderChromeSizes.bottomNavIcon,
        color: ink,
      );
    }

    return NavPillCell(
      glyph: glyph,
      label: destination.label(context.l10n),
      semanticLabel: destination.semanticLabel(context.l10n),
      isSelected: isSelected,
      accent: primary,
      onTap: onTap,
    );
  }
}
