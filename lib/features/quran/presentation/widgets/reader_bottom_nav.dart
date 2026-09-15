import 'package:flutter/material.dart';
import 'package:flutter_remix/flutter_remix.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../../../../core/theme/app_tokens.dart';
import '../../../../core/theme/reader_chrome_tokens.dart';
import 'reader_glass_capsule.dart';

/// Plain black in light mode, plain white in dark — the same flat,
/// maximum-contrast ink [ReaderBarButton] draws the top bar's own glyphs
/// with, rather than [ReaderChromeColors.inactive]'s warmer, lower-contrast
/// one. The two bars are one sheet cut in half by the page (see
/// [ReaderGlassCapsule]); an inactive destination down here has to read as
/// the same ink as an action up there, not a softer cousin of it.
Color _iconInk(BuildContext context) =>
    Theme.of(context).brightness == Brightness.dark
    ? Colors.white
    : Colors.black;

/// Where the bottom bar can take the reader.
///
/// Five, and five is the ceiling: a sixth destination on a phone's width
/// leaves each one too narrow to carry a label, and a bar where only some
/// items are labelled is the bar this one replaced.
enum ReaderDestination {
  /// The Mushaf itself — the screen the bar is drawn on, and so the selected
  /// destination for as long as the reader is reading.
  explore(
    label: 'Explore',
    // The _fill cut, not _line: the two glyphs already drawn from an asset
    // (Tools, Audio) are solid shapes, and an outline glyph's thin stroke
    // sits at a visibly lighter weight beside them even at the same ink —
    // the bar needs one weight of mark, not two.
    icon: FlutterRemix.compass_3_fill,
    semanticLabel: 'Explore the Mushaf',
  ),

  /// The Surah / Juz index.
  surahs(
    label: 'Surahs',
    icon: FlutterRemix.book_2_fill,
    semanticLabel: 'Surah and Juz index',
  ),

  /// The tool catalogue — Bookmarks among them, alongside Search, Go to
  /// Page, Reciters and Settings. One destination rather than a slot per
  /// tool, which is what this bar had room for only as long as the app had
  /// few enough tools to count on one hand.
  tools(
    label: 'Tools',
    svgAsset: 'assets/icon/tools.svg',
    semanticLabel: 'Bookmarks, search, reciters and more',
  ),

  /// Reciters and downloaded recitation.
  audio(
    label: 'Audio',
    svgAsset: 'assets/icon/headphone-fill.svg',
    semanticLabel: 'Reciters and recitation',
  ),

  /// Subac — alternating recitation, the app's memorisation session.
  memorize(
    label: 'Memorize',
    icon: FlutterRemix.repeat_2_fill,
    semanticLabel: 'Memorisation session',
  );

  final String label;

  /// The glyph, from the app's icon font. Exactly one of [icon] and
  /// [svgAsset] is given — the same rule [ReaderBarButton] draws the top
  /// bar's own glyphs by.
  final IconData? icon;

  /// The glyph, as one of the app's own SVGs under `assets/icon/` — preferred
  /// over [icon] wherever such an asset already exists, so the two bars draw
  /// from the same set of hand-drawn glyphs rather than mixing in an icon
  /// font's.
  final String? svgAsset;

  /// What a screen reader announces. The visible [label] is one word because
  /// it has 11sp and a fifth of the screen to live in; the spoken label has
  /// no such budget and can say what the destination is.
  final String semanticLabel;

  const ReaderDestination({
    required this.label,
    this.icon,
    this.svgAsset,
    required this.semanticLabel,
  }) : assert(
         (icon == null) != (svgAsset == null),
         'Give exactly one of icon or svgAsset.',
       );
}

/// The reader's bottom navigation bar: the same floating glass capsule the
/// top bar is — see [ReaderGlassCapsule] — with every destination labelled.
///
/// Not a [NavigationBar]. Material 3's bar insists on a pill behind the
/// selected item, an indicator animation that resizes it, and an 80dp height
/// that a reading screen cannot spare. Here colour alone carries selection —
/// gold against the same brown ink everything else in the chrome is drawn in
/// — and nothing moves or changes size when the selection does.
///
/// The bar rides the same [visible] flag the top bar does so the two leave
/// and return together; it slides down off its own edge rather than up.
class ReaderBottomNav extends StatelessWidget {
  /// False slides the bar down and out of frame.
  final bool visible;

  /// The destination whose glyph turns gold, or null while none applies.
  ///
  /// Every destination but Explore opens somewhere else and leaves the
  /// reader as it was, so tapping one is not "switching tabs" the way a
  /// [NavigationBar] would read it — Explore is simply where the reader
  /// already is, not a fourth destination reached by tapping it, and it
  /// stays the same flat ink as the rest. Gold marks *state*, not position:
  /// today that is only Memorize, and only once a Subac session is actually
  /// running.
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

    return AnimatedSlide(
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
            child: Row(
              children: [
                for (final destination in ReaderDestination.values)
                  Expanded(
                    child: _Destination(
                      destination: destination,
                      isSelected: destination == selected,
                      colors: colors,
                      onTap: () => onSelected(destination),
                    ),
                  ),
              ],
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
  final ReaderChromeColors colors;
  final VoidCallback onTap;

  const _Destination({
    required this.destination,
    required this.isSelected,
    required this.colors,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final ink = isSelected ? colors.active : _iconInk(context);

    final asset = destination.svgAsset;
    final glyph = asset != null
        ? SvgPicture.asset(
            asset,
            width: ReaderChromeSizes.bottomNavIcon,
            height: ReaderChromeSizes.bottomNavIcon,
            colorFilter: ColorFilter.mode(ink, BlendMode.srcIn),
          )
        : Icon(
            destination.icon,
            size: ReaderChromeSizes.bottomNavIcon,
            color: ink,
          );

    return Semantics(
      button: true,
      selected: isSelected,
      label: destination.semanticLabel,
      excludeSemantics: true,
      child: Material(
        type: MaterialType.transparency,
        child: InkResponse(
          onTap: onTap,
          // Covers the whole cell rather than a circle in the middle of it,
          // so the ripple says the label was hit too.
          containedInkWell: true,
          highlightShape: BoxShape.rectangle,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              glyph,
              const SizedBox(height: ReaderChromeSizes.bottomNavLabelGap),
              _Label(
                label: destination.label,
                isSelected: isSelected,
                ink: ink,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A destination's label, laid out at its *selected* width whether or not it
/// is selected.
///
/// Selection changes the weight from 400 to 500, and a heavier string is a
/// wider string — enough to nudge the label under its own icon as the reader
/// moves between destinations. So an invisible w500 copy reserves the width
/// and the real label — at whatever weight it currently wears — is centred
/// on top of it. The result is a bar where tapping changes exactly one
/// thing: the colour.
///
/// A stacked, same-pipeline copy rather than a lone [SizedBox] sized from a
/// separate [TextPainter] measurement: two independent layout passes over
/// the same string do not always agree down to the pixel — real devices
/// showed the gap wide enough to flip the visible label into `ellipsis`, and
/// once that kicked in the engine's own trimming logic gave up several
/// characters, not the one it was short by. Both copies here are ordinary
/// [Text] widgets laid out by the same [RenderParagraph] code path, so
/// whatever width one settles on is exactly the width the other needs.
///
/// The invisible copy is excluded from the semantics tree and content
/// selection with [ExcludeSemantics], so a screen reader and `find.text`
/// alike see the one real label, not two identical strings.
class _Label extends StatelessWidget {
  final String label;
  final bool isSelected;
  final Color ink;

  const _Label({
    required this.label,
    required this.isSelected,
    required this.ink,
  });

  static const TextStyle _base = TextStyle(
    fontSize: ReaderChromeSizes.bottomNavLabel,
    height: 1.1,
  );

  @override
  Widget build(BuildContext context) {
    return Stack(
      alignment: Alignment.center,
      children: [
        // The measuring stick: painted nowhere, but still laid out and still
        // reserving its own footprint (`maintainSize`), which is what lets
        // the Stack take its width from it.
        ExcludeSemantics(
          child: Visibility(
            visible: false,
            maintainSize: true,
            maintainAnimation: true,
            maintainState: true,
            child: Text(
              label,
              maxLines: 1,
              style: _base.copyWith(fontWeight: FontWeight.w500),
            ),
          ),
        ),
        Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: _base.copyWith(
            color: ink,
            fontWeight: isSelected ? FontWeight.w500 : FontWeight.w400,
          ),
        ),
      ],
    );
  }
}
