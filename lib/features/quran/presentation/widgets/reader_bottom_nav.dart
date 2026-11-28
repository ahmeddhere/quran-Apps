import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../../../../core/theme/app_tokens.dart';
import '../../../../core/theme/reader_chrome_tokens.dart';
import '../../../../core/widgets/nav_pill.dart';
import '../../../../l10n/l10n.dart';
import 'reader_glass_capsule.dart';

/// Where the bottom bar can take the reader.
///
/// Five, in the order they're declared and drawn: the Mushaf, the Library,
/// Tools (Adawaat) in the middle, saved reading Sessions, and Hadith. Audio's own controls live in
/// the floating mini player rather than a nav slot now that it has one;
/// Surahs/Juz already open from the top bar's own index menu
/// ([ReaderTopBar.onMenu]); Settings is a row inside [ReaderDestination.tools]
/// rather than a slot of its own, and also still one tap away from the top
/// bar itself ([ReaderTopBar.onSettings]).
enum ReaderDestination {
  /// The Mushaf itself — the screen the bar is drawn on, and so the selected
  /// destination for as long as the reader is reading.
  quran('quran'),

  /// Maktabada, the Library — Duruus, Muxaadaraat, Fiqh al-Shafi'i and the
  /// day's reminder, see
  /// `ToolsScreen` (and `FiqhScreen`, which every Fiqh screen marks as this
  /// destination since Fiqh lives inside the Library).
  tools('library'),

  /// Adawaat, the tool catalogue — the Activity Report, Tasbih, Adkar, the
  /// Hijri calendar, Qibla and the Adhkar card; see
  /// `AdawaatScreen`. The middle slot.
  adawaat('tools'),

  /// Saved reading positions — see `ReadingSessionsScreen`.
  sessions('sessions'),

  /// The Hadith collections — see `HadithScreen`.
  hadith('hadith');

  /// The one word shown under the selected destination.
  String label(AppLocalizations l10n) => switch (this) {
    ReaderDestination.quran => l10n.appTitle,
    ReaderDestination.adawaat => l10n.libraryTools,
    ReaderDestination.tools => l10n.libraryTitle,
    ReaderDestination.sessions => l10n.commonSessions,
    ReaderDestination.hadith => l10n.commonHadith,
  };

  /// The glyph's base name under `assets/final-icons/svg/`. Each destination
  /// ships four pre-coloured SVGs — `<name>_<active|inactive>_<light|dark>.svg`
  /// — so the glyph is drawn as-is rather than tinted; see [glyphAsset].
  final String iconName;

  /// The SVG for this destination in the given selection state and theme.
  String glyphAsset({required bool active, required bool dark}) =>
      'assets/final-icons/svg/${iconName}_${active ? 'active' : 'inactive'}_'
      '${dark ? 'dark' : 'light'}.svg';

  /// What a screen reader announces. The visible [label] is one word because
  /// it has 11sp and a fifth of the screen to live in; the spoken label has
  /// no such budget and can say what the destination is.
  String semanticLabel(AppLocalizations l10n) => switch (this) {
    ReaderDestination.quran => l10n.navQuranSemantic,
    ReaderDestination.adawaat => l10n.libraryTools,
    ReaderDestination.tools => l10n.navToolsSemantic,
    ReaderDestination.sessions => l10n.navSessionsSemantic,
    ReaderDestination.hadith => l10n.navHadithSemantic,
  };

  const ReaderDestination(this.iconName);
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
        // Faded as well as slid: on edge-to-edge phones the slide alone can
        // leave the capsule's top edge and selected pill peeking up from
        // under the gesture bar.
        child: AnimatedOpacity(
          opacity: visible ? 1 : 0,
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

    // Pre-coloured per state and theme, so drawn untinted.
    final glyph = SvgPicture.asset(
      destination.glyphAsset(
        active: isSelected,
        dark: Theme.of(context).brightness == Brightness.dark,
      ),
      width: ReaderChromeSizes.bottomNavIcon,
      height: ReaderChromeSizes.bottomNavIcon,
    );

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
