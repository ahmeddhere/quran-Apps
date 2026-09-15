import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_remix/flutter_remix.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../../../../core/theme/app_tokens.dart';
import '../../../../core/theme/reader_chrome_tokens.dart';
import 'reader_glass_capsule.dart';

/// Plain black in light mode, plain white in dark — the top bar's glyphs
/// deliberately skip [ReaderChromeColors.inactive]'s warm, low-contrast ink
/// for flat, maximum-contrast icons instead.
Color _iconInk(BuildContext context) =>
    Theme.of(context).brightness == Brightness.dark
    ? Colors.white
    : Colors.black;

/// One action in the reader's chrome: a glyph, a 44dp square to hit it in,
/// and a label a screen reader can read out.
///
/// Public because the reader's own stateful actions — the bookmark toggle
/// above all — have to be built by the screen that owns their state, and they
/// must still be the same size and the same ink as the actions beside them. A
/// bar whose buttons are each sized where they happen to be written is a bar
/// whose buttons are each a different size.
class ReaderBarButton extends StatelessWidget {
  /// The glyph, from the app's icon font. Exactly one of [icon] and
  /// [svgAsset] is given.
  final IconData? icon;

  /// The glyph, as one of the app's own SVGs under `assets/icon/` — the
  /// bar's preferred source; [icon] only stands in where no such asset
  /// exists yet (the bookmark toggle's two states, the search glass).
  final String? svgAsset;

  /// Read out by a screen reader and shown as the long-press tooltip. Phrase
  /// it as the action, not the picture: "Search the Mushaf", never
  /// "magnifier".
  final String label;

  /// Null disables the button — it keeps its square, so nothing beside it
  /// moves when an action becomes unavailable.
  final VoidCallback? onPressed;

  /// Defaults to flat black on light, flat white on dark (see [_iconInk]).
  /// Only ever overridden for a toggle that is currently on.
  final Color? color;

  /// True has the glyph cross through a quarter turn rather than swap
  /// instantly — for a button whose glyph itself is the state, like the
  /// theme switch, where an instant swap reads as a glitch rather than a
  /// change the tap caused.
  final bool animateSwitch;

  const ReaderBarButton({
    super.key,
    this.icon,
    this.svgAsset,
    required this.label,
    required this.onPressed,
    this.color,
    this.animateSwitch = false,
  }) : assert(
         (icon == null) != (svgAsset == null),
         'Give exactly one of icon or svgAsset.',
       );

  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null;
    final ink = color ?? _iconInk(context);
    final tint = enabled ? ink : ink.withValues(alpha: 0.38);

    final asset = svgAsset;
    final glyph = asset != null
        ? SvgPicture.asset(
            asset,
            key: animateSwitch ? ValueKey(asset) : null,
            width: ReaderChromeSizes.topBarIcon,
            height: ReaderChromeSizes.topBarIcon,
            colorFilter: ColorFilter.mode(tint, BlendMode.srcIn),
          )
        : Icon(
            icon,
            key: animateSwitch ? ValueKey(icon) : null,
            size: ReaderChromeSizes.topBarIcon,
            color: tint,
          );

    return Semantics(
      button: true,
      enabled: enabled,
      label: label,
      // The icon carries no text of its own, so the node above is the only
      // label; letting the Icon contribute as well has the screen reader
      // announce the glyph's own name after it.
      excludeSemantics: true,
      child: Tooltip(
        message: label,
        child: SizedBox.square(
          dimension: ReaderChromeSizes.topBarTapTarget,
          child: Material(
            type: MaterialType.transparency,
            child: InkResponse(
              onTap: onPressed,
              radius: ReaderChromeSizes.topBarTapTarget / 2,
              child: Center(
                child: animateSwitch
                    ? _FlipSwitcher(
                        duration: AppMotion.duration(
                          context,
                          AppMotion.standard,
                        ),
                        child: glyph,
                      )
                    : glyph,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Swaps [child] by turning it through its own vertical axis — a quarter turn
/// closed, then the new glyph opening back out — the way a flipped card or a
/// coin shows its other face rather than one picture dissolving into another.
///
/// A plain [AnimatedSwitcher] already gives each child its own 0→1 timeline,
/// forward for the glyph coming in and reversed for the one leaving; feeding
/// both through the same rotation tween is what turns that into one
/// continuous turn instead of two independent fades.
class _FlipSwitcher extends StatelessWidget {
  final Widget child;
  final Duration duration;

  const _FlipSwitcher({required this.child, required this.duration});

  @override
  Widget build(BuildContext context) {
    return AnimatedSwitcher(
      duration: duration,
      switchInCurve: AppMotion.enter,
      switchOutCurve: AppMotion.enter,
      transitionBuilder: (child, animation) {
        final turn = Tween<double>(
          begin: math.pi / 2,
          end: 0,
        ).animate(animation);
        return AnimatedBuilder(
          animation: turn,
          child: child,
          builder: (context, child) => Transform(
            alignment: Alignment.center,
            transform: Matrix4.identity()
              ..setEntry(3, 2, 0.0025)
              ..rotateY(turn.value),
            child: Opacity(
              // The glyph is edge-on and unreadable for the last stretch of
              // each half-turn regardless; fading it out over exactly that
              // stretch hides the flattened sliver a flat icon otherwise
              // shows at 90°, without shortening the turn itself.
              opacity: (1 - (turn.value / (math.pi / 2))).clamp(0.0, 1.0),
              child: child,
            ),
          ),
        );
      },
      child: child,
    );
  }
}

/// The reader's top bar: a single floating capsule of frosted glass, held
/// clear of all three screen edges, with the Mushaf passing visibly behind
/// it.
///
/// It is deliberately not an [AppBar]. Material's bar brings a shape, an
/// elevation overlay, a surface tint and a leading/actions layout that would
/// all have to be argued back down to nothing here. It slides off the top of
/// the screen when [visible] goes false.
///
/// The row inside reads left to right:
///
///   menu  ‹———————— search ————————›  bookmark · theme · settings
///
/// — the hamburger anchors the leading edge, a pill-shaped search field
/// stretches to fill whatever room is left (the one control whose width
/// should follow the screen rather than its own content), and the trailing
/// edge closes with settings last of all — the one control that leaves the
/// reader for another screen entirely, so it sits furthest from the thumb's
/// natural rest position. Nothing is ever added past this set. A reading
/// screen that grows another control has stopped being one.
class ReaderTopBar extends StatelessWidget {
  /// False slides the bar up and out of frame. Driven by
  /// `ReaderChromeController` — the same flag the bottom bar rides, so the
  /// two always move together.
  final bool visible;

  /// 0..1 through the Mushaf, drawn as a short rule along the inside of the
  /// capsule's foot — see [_ProgressRule].
  final double progress;

  final VoidCallback onMenu;
  final VoidCallback onSearch;
  final VoidCallback onSettings;

  /// Flips the app between light and dark. The switch shows which of the two
  /// is live from the ambient [Theme], so it never needs telling.
  final VoidCallback onToggleTheme;

  /// The bookmark toggle, built by the reader because only the reader knows
  /// whether this page is saved. Expected to be a [ReaderBarButton].
  final Widget bookmarkAction;

  const ReaderTopBar({
    super.key,
    required this.visible,
    required this.progress,
    required this.onMenu,
    required this.onSearch,
    required this.onSettings,
    required this.onToggleTheme,
    required this.bookmarkAction,
  });

  /// The band at the top of the screen the bar needs — what a caller must
  /// reserve for it in a [Stack].
  ///
  /// The status-bar inset, the gap above the capsule, the capsule, and the
  /// gap below it. That last gap is the difference between a floating bar and
  /// a stuck-on one: without it the first line of the page runs up under the
  /// glass.
  static double heightOf(BuildContext context) =>
      MediaQuery.paddingOf(context).top +
      ReaderChromeSizes.capsuleGap +
      ReaderChromeSizes.capsuleHeight +
      ReaderChromeSizes.capsuleGap;

  @override
  Widget build(BuildContext context) {
    final colors = ReaderChromeColors.of(context);

    return AnimatedSlide(
      offset: visible ? ReaderChromeMotion.shown : ReaderChromeMotion.hiddenUp,
      duration: AppMotion.duration(context, ReaderChromeMotion.slide),
      curve: ReaderChromeMotion.slideCurve,
      child: IgnorePointer(
        ignoring: !visible,
        child: Padding(
          padding: EdgeInsets.only(
            top: MediaQuery.paddingOf(context).top + ReaderChromeSizes.capsuleGap,
            left: ReaderChromeSizes.capsuleMargin,
            right: ReaderChromeSizes.capsuleMargin,
          ),
          child: ReaderGlassCapsule(
            colors: colors,
            height: ReaderChromeSizes.capsuleHeight,
            child: Stack(
              children: [
                Padding(
                  padding: const EdgeInsetsDirectional.only(
                    start: ReaderChromeSizes.capsulePadding,
                    end: ReaderChromeSizes.capsulePadding,
                  ),
                  child: Row(
                    children: [
                      ReaderBarButton(
                        svgAsset: 'assets/icon/humbarg.svg',
                        label: 'Index and menu',
                        onPressed: onMenu,
                      ),
                      // The one control sized by the screen instead of its
                      // own content — a search field reads as an entry point
                      // exactly because it is the widest thing in the bar.
                      Expanded(
                        child: _SearchPill(onTap: onSearch),
                      ),
                      bookmarkAction,
                      _ThemeToggle(onToggle: onToggleTheme),
                      ReaderBarButton(
                        svgAsset: 'assets/icon/settings-5-fill.svg',
                        label: 'Settings',
                        onPressed: onSettings,
                      ),
                    ],
                  ),
                ),
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  child: _ProgressRule(progress: progress, colors: colors),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// How far through the Mushaf the reader is, as a short rule along the inside
/// of the capsule's foot.
///
/// Inset by the capsule's own radius at both ends, so the curve of the glass
/// never cuts it off mid-stroke — the rule stops where the straight part of
/// the edge does. It fills from the trailing edge because the Mushaf does,
/// which [AlignmentDirectional] gives for free in either text direction.
class _ProgressRule extends StatelessWidget {
  final double progress;
  final ReaderChromeColors colors;

  const _ProgressRule({required this.progress, required this.colors});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: ReaderChromeSizes.capsuleHeight / 2,
      ),
      child: SizedBox(
        height: 2,
        child: Align(
          alignment: AlignmentDirectional.centerEnd,
          child: FractionallySizedBox(
            widthFactor: progress.clamp(0.0, 1.0),
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: colors.active,
                borderRadius: BorderRadius.circular(1),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The centre control: a pill standing in for a search field without being
/// one. It opens the reader's real search sheet on tap rather than taking
/// text itself — a field that cannot be typed into while looking exactly
/// like one is the wrong affordance — so it reads as a label, not editable
/// text.
///
/// Sized by [Expanded] at the call site rather than by its own content: the
/// one control in the bar that should visibly claim whatever room the
/// hamburger and the trailing icons leave behind, the way a search box does
/// in any bar it sits in.
class _SearchPill extends StatelessWidget {
  final VoidCallback onTap;

  const _SearchPill({required this.onTap});

  @override
  Widget build(BuildContext context) {
    final colors = ReaderChromeColors.of(context);
    final textTheme = Theme.of(context).textTheme;
    final ink = _iconInk(context);

    return Semantics(
      button: true,
      label: 'Search the Mushaf',
      excludeSemantics: true,
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(
            ReaderChromeSizes.toggleHeight / 2,
          ),
          child: Container(
            height: ReaderChromeSizes.toggleHeight,
            padding: const EdgeInsetsDirectional.only(start: AppSpacing.sm),
            decoration: BoxDecoration(
              // The one background in the bar still drawn from the warm
              // chrome palette rather than flat black/white — a pure black
              // or white panel inside glass this thin would read as a hole
              // punched through it, not a field sitting on top.
              color: colors.toggleTrack,
              borderRadius: BorderRadius.circular(
                ReaderChromeSizes.toggleHeight / 2,
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  FlutterRemix.search_line,
                  size: ReaderChromeSizes.toggleIcon,
                  color: ink,
                ),
                const SizedBox(width: AppSpacing.xs),
                Flexible(
                  child: Text(
                    'Search the Mushaf',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: textTheme.bodySmall?.copyWith(
                      color: ink.withValues(alpha: 0.75),
                    ),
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

/// The light/dark switch: one glyph, not two. Where the old track held a sun
/// and a moon side by side, this holds only whichever is true right now —
/// the trailing corner has four controls to fit already, and a second
/// dimmed glyph only earns its keep on a switch that stands alone.
///
/// What replaces the dimmed twin as the sign of *what happens on tap* is
/// motion: the glyph flips through its own edge — a quarter turn out, swap,
/// a quarter turn in — the way a card or a coin turns over to show its other
/// face, so the change reads as one glyph becoming the other rather than a
/// cross-fade of two unrelated icons.
class _ThemeToggle extends StatelessWidget {
  final VoidCallback onToggle;

  const _ThemeToggle({required this.onToggle});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return ReaderBarButton(
      svgAsset: isDark
          ? 'assets/icon/moon-fill.svg'
          : 'assets/icon/sun-fill.svg',
      label: isDark ? 'Switch to light mode' : 'Switch to dark mode',
      onPressed: onToggle,
      animateSwitch: true,
    );
  }
}

