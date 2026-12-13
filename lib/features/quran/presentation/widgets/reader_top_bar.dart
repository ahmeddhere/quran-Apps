import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_remix/flutter_remix.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../../../../core/theme/app_tokens.dart';
import '../../../../core/theme/directional_icons.dart';
import '../../../../core/theme/mushaf_colors.dart';
import '../../../../core/theme/reader_chrome_tokens.dart';
import '../../../../l10n/l10n.dart';
import 'reader_glass_capsule.dart';

/// The scheme's full-strength ink — the top bar's glyphs deliberately skip
/// [ReaderChromeColors.inactive]'s muted ink for flat, maximum-contrast icons
/// instead. The palette's warm near-black / off-white rather than pure black
/// and white, so the glyphs are the same ink as every title in the app.
Color _iconInk(BuildContext context) => Theme.of(context).colorScheme.onSurface;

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

  /// True mirrors the glyph in a right-to-left interface — for a glyph with
  /// a direction of its own, like the menu's ragged lines, which should hang
  /// from the reading-order start edge in Arabic as they do in Somali and
  /// English. Symmetric glyphs leave it off.
  final bool matchTextDirection;

  const ReaderBarButton({
    super.key,
    this.icon,
    this.svgAsset,
    required this.label,
    required this.onPressed,
    this.color,
    this.animateSwitch = false,
    this.matchTextDirection = false,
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
            matchTextDirection: matchTextDirection,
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
///   menu  ‹———————— search ————————›  bookmark · theme · ⋮
///
/// — the hamburger anchors the leading edge, a pill-shaped search field
/// stretches to fill whatever room is left (the one control whose width
/// should follow the screen rather than its own content), and the trailing
/// edge closes with the overflow menu last of all — it holds AI Search, Go
/// to Page and Settings, the controls that either open a sheet of their own
/// or leave the reader for another screen entirely, so they sit furthest
/// from the thumb's natural rest position. Nothing is ever added past this
/// set. A reading screen that grows another control has stopped being one.
///
/// A tap on the pill swaps that whole row for a back glyph, the field
/// itself now focused and editable, and a clear glyph — see
/// [searchActive] — rather than leaving the reader's own screen. Results
/// are the caller's concern, not this widget's: they drop down from the
/// capsule's own foot, over the page, exactly the way the ⋮ menu does.
class ReaderTopBar extends StatelessWidget {
  /// False slides the bar up and out of frame. Driven by
  /// `ReaderChromeController` — the same flag the bottom bar rides, so the
  /// two always move together.
  final bool visible;

  /// 0..1 through the Mushaf, drawn as a short rule along the inside of the
  /// capsule's foot — see [_ProgressRule].
  final double progress;

  final VoidCallback onMenu;

  /// The overflow menu's three actions — Go to Page, Settings and Help, in
  /// that order.
  final VoidCallback onGoToPage;
  final VoidCallback onSettings;
  final VoidCallback onHelp;

  /// Flips the app between light and dark. The switch shows which of the two
  /// is live from the ambient [Theme], so it never needs telling.
  final VoidCallback onToggleTheme;

  /// The bookmark toggle, built by the reader because only the reader knows
  /// whether this page is saved. Expected to be a [ReaderBarButton].
  final Widget bookmarkAction;

  /// True morphs the [ReaderSearchPill] in place into a real, focused text field —
  /// the reader's own state, since the results it drives live below the bar
  /// rather than inside it. Everything else in the row hides while this is
  /// true: a back glyph and a clear button either side of the field are all
  /// the row has room for once the field actually claims the width the pill
  /// only used to suggest.
  final bool searchActive;

  final TextEditingController searchController;
  final FocusNode searchFocusNode;

  /// A tap on the pill, with the row still in its ordinary state.
  final VoidCallback onSearchActivate;

  /// Every keystroke, and the clear button — both just change the text, so
  /// they share one callback.
  final ValueChanged<String> onSearchChanged;
  final ValueChanged<String> onSearchSubmitted;

  /// The back glyph that ends the search and folds the field back into the
  /// pill.
  final VoidCallback onSearchClose;

  const ReaderTopBar({
    super.key,
    required this.visible,
    required this.progress,
    required this.onMenu,
    required this.onGoToPage,
    required this.onSettings,
    required this.onHelp,
    required this.onToggleTheme,
    required this.bookmarkAction,
    required this.searchActive,
    required this.searchController,
    required this.searchFocusNode,
    required this.onSearchActivate,
    required this.onSearchChanged,
    required this.onSearchSubmitted,
    required this.onSearchClose,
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
            top:
                MediaQuery.paddingOf(context).top +
                ReaderChromeSizes.capsuleGap,
            left: ReaderChromeSizes.capsuleMargin,
            right: ReaderChromeSizes.capsuleMargin,
          ),
          child: ReaderGlassCapsule(
            colors: colors,
            height: ReaderChromeSizes.capsuleHeight,
            child: Stack(
              // Centred, not the Stack's default top-start: the icon row
              // (topBarTapTarget, 44) sits a few px shorter than the capsule
              // itself (capsuleHeight, 48), and left at the default alignment
              // that whole gap collects under the row instead of splitting
              // evenly around it — the icons read as pinned to the top edge
              // of the glass rather than sitting in the middle of it. The
              // progress rule stays put; it is `Positioned` with its own
              // `bottom: 0`, which an explicit `Stack` alignment never moves.
              alignment: Alignment.center,
              children: [
                Padding(
                  padding: const EdgeInsetsDirectional.only(
                    start: ReaderChromeSizes.capsulePadding,
                    end: ReaderChromeSizes.capsulePadding,
                  ),
                  child: searchActive
                      ? ReaderSearchRow(
                          hint: context.l10n.topBarSearchMushafOrPage,
                          controller: searchController,
                          focusNode: searchFocusNode,
                          onChanged: onSearchChanged,
                          onSubmitted: onSearchSubmitted,
                          onClose: onSearchClose,
                        )
                      : Row(
                          children: [
                            ReaderBarButton(
                              svgAsset: 'assets/icon/humbarg.svg',
                              label: context.l10n.topBarIndexAndMenu,
                              onPressed: onMenu,
                              matchTextDirection: true,
                            ),
                            // The one control sized by the screen instead of
                            // its own content — a search field reads as an
                            // entry point exactly because it is the widest
                            // thing in the bar.
                            Expanded(
                              child: ReaderSearchPill(
                                label: context.l10n.topBarSearchMushaf,
                                onTap: onSearchActivate,
                              ),
                            ),
                            bookmarkAction,
                            ThemeToggle(onToggle: onToggleTheme),
                            _OverflowMenuButton(
                              onGoToPage: onGoToPage,
                              onSettings: onSettings,
                              onHelp: onHelp,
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
/// one. A tap morphs the row into [_InlineSearchField] — see
/// [ReaderTopBar.searchActive] — rather than taking text itself, so this
/// reads as a label, not editable text, until that happens.
///
/// Sized by [Expanded] at the call site rather than by its own content: the
/// one control in the bar that should visibly claim whatever room the
/// hamburger and the trailing icons leave behind, the way a search box does
/// in any bar it sits in.
///
/// Public for the Hadith reader's bar, which searches its book the same way.
class ReaderSearchPill extends StatelessWidget {
  final String label;
  final VoidCallback onTap;

  const ReaderSearchPill({super.key, required this.label, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final colors = ReaderChromeColors.of(context);
    final textTheme = Theme.of(context).textTheme;
    final ink = _iconInk(context);

    return Semantics(
      button: true,
      label: label,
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
                    label,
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

/// The whole bar while a search is under way: a back glyph, the focused
/// field, and a clear glyph once there is something to clear.
class ReaderSearchRow extends StatelessWidget {
  final String hint;
  final TextEditingController controller;
  final FocusNode focusNode;

  /// Every keystroke, and the clear button.
  final ValueChanged<String> onChanged;
  final ValueChanged<String> onSubmitted;
  final VoidCallback onClose;

  const ReaderSearchRow({
    super.key,
    required this.hint,
    required this.controller,
    required this.focusNode,
    required this.onChanged,
    required this.onSubmitted,
    required this.onClose,
  });

  @override
  Widget build(BuildContext context) => Row(
    children: [
      ReaderBarButton(
        icon: DirectionalIcons.back,
        label: context.l10n.topBarCloseSearch,
        onPressed: onClose,
      ),
      Expanded(
        child: _InlineSearchField(
          hint: hint,
          controller: controller,
          focusNode: focusNode,
          onChanged: onChanged,
          onSubmitted: onSubmitted,
        ),
      ),
      _SearchClearButton(
        controller: controller,
        onClear: () {
          controller.clear();
          onChanged('');
        },
      ),
    ],
  );
}

/// What [ReaderSearchPill] becomes once [ReaderTopBar.searchActive] is true: a
/// real, focused field claiming the same width the pill used to merely
/// suggest. No border and no background of its own — the glass capsule
/// around it already frames the field, the same way the old full-screen
/// search's [AppBar] title needed none either.
class _InlineSearchField extends StatelessWidget {
  final String hint;
  final TextEditingController controller;
  final FocusNode focusNode;
  final ValueChanged<String> onChanged;
  final ValueChanged<String> onSubmitted;

  const _InlineSearchField({
    required this.hint,
    required this.controller,
    required this.focusNode,
    required this.onChanged,
    required this.onSubmitted,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final ink = _iconInk(context);

    return TextField(
      controller: controller,
      focusNode: focusNode,
      autofocus: true,
      textInputAction: TextInputAction.search,
      style: theme.textTheme.bodyMedium?.copyWith(color: ink),
      cursorColor: ink,
      decoration: InputDecoration(
        hintText: hint,
        hintStyle: theme.textTheme.bodyMedium?.copyWith(
          color: ink.withValues(alpha: 0.55),
        ),
        border: InputBorder.none,
        enabledBorder: InputBorder.none,
        focusedBorder: InputBorder.none,
        // The capsule already frames the field; the theme's outlined default
        // would draw a box inside a box.
        isCollapsed: true,
      ),
      onChanged: onChanged,
      onSubmitted: onSubmitted,
    );
  }
}

/// The clear glyph beside the active field — present only once there is
/// something to clear, so an empty field's trailing edge is just glass, the
/// same way the pill's was.
class _SearchClearButton extends StatelessWidget {
  final TextEditingController controller;
  final VoidCallback onClear;

  const _SearchClearButton({required this.controller, required this.onClear});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<TextEditingValue>(
      valueListenable: controller,
      builder: (context, value, _) => value.text.isEmpty
          ? const SizedBox.square(dimension: ReaderChromeSizes.topBarTapTarget)
          : ReaderBarButton(
              icon: FlutterRemix.close_line,
              label: context.l10n.topBarClearSearch,
              onPressed: onClear,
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
///
/// Public for `AppBarThemeToggle`, the same switch on every other section's
/// app bar.
class ThemeToggle extends StatelessWidget {
  final VoidCallback onToggle;

  /// See [ReaderBarButton.color].
  final Color? color;

  const ThemeToggle({super.key, required this.onToggle, this.color});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return ReaderBarButton(
      svgAsset: isDark
          ? 'assets/icon/moon-fill.svg'
          : 'assets/icon/sun-fill.svg',
      label: isDark
          ? context.l10n.topBarLightMode
          : context.l10n.topBarDarkMode,
      onPressed: onToggle,
      color: color,
      animateSwitch: true,
    );
  }
}

/// What each row of [_OverflowMenuButton]'s menu does when tapped.
enum _OverflowAction { goToPage, settings, help }

/// The trailing ⋮ button that closes the top bar: a single glyph standing in
/// for three actions the row no longer has width to show as their own
/// icons — Go to Page, Settings and Help — rather than one more square
/// competing with bookmark and theme for the same sliver of glass.
///
/// Built on [PopupMenuButton] rather than a bespoke overlay: Flutter's own
/// menu already gives an origin-aware scale-and-fade anchored to the button
/// that opened it, which is exactly the entrance a popover like this one
/// should have. Only its shape, surface and timing are tuned to sit inside
/// the reader's own frosted glass rather than Material's default sheet.
class _OverflowMenuButton extends StatelessWidget {
  final VoidCallback onGoToPage;
  final VoidCallback onSettings;
  final VoidCallback onHelp;

  const _OverflowMenuButton({
    required this.onGoToPage,
    required this.onSettings,
    required this.onHelp,
  });

  @override
  Widget build(BuildContext context) {
    final ink = _iconInk(context);
    final mushafColors = MushafColors.of(context);

    return Semantics(
      button: true,
      label: context.l10n.topBarMoreOptions,
      excludeSemantics: true,
      child: SizedBox.square(
        dimension: ReaderChromeSizes.topBarTapTarget,
        child: PopupMenuButton<_OverflowAction>(
          tooltip: context.l10n.topBarMoreOptions,
          padding: EdgeInsets.zero,
          icon: Icon(
            Icons.more_vert,
            size: ReaderChromeSizes.topBarIcon,
            color: ink,
          ),
          // Below the button and nudged inward, so the menu's own top-end
          // corner — its scale origin — lands under the glyph that opened it
          // rather than off past the capsule's trailing edge.
          offset: const Offset(0, ReaderChromeSizes.topBarTapTarget - 8),
          color: mushafColors.readerBar,
          surfaceTintColor: Colors.transparent,
          elevation: 6,
          shape: RoundedRectangleBorder(borderRadius: AppRadius.medium),
          constraints: const BoxConstraints(minWidth: 200),
          // Fast, ease-out and short — a menu the reader opens often, never a
          // modal centrepiece, so it should feel closer to instant than a
          // sheet does.
          popUpAnimationStyle: AnimationStyle(
            duration: AppMotion.duration(context, AppMotion.fast),
            curve: AppMotion.enter,
            reverseCurve: AppMotion.exit,
          ),
          onSelected: (action) {
            switch (action) {
              case _OverflowAction.goToPage:
                onGoToPage();
              case _OverflowAction.settings:
                onSettings();
              case _OverflowAction.help:
                onHelp();
            }
          },
          itemBuilder: (context) => [
            _OverflowMenuItem(
              value: _OverflowAction.goToPage,
              icon: FlutterRemix.file_list_3_line,
              label: context.l10n.goToPageTitle,
              ink: mushafColors.onReaderBar,
            ),
            _OverflowMenuItem(
              value: _OverflowAction.settings,
              icon: FlutterRemix.settings_4_line,
              label: context.l10n.commonSettings,
              ink: mushafColors.onReaderBar,
            ),
            _OverflowMenuItem(
              value: _OverflowAction.help,
              icon: FlutterRemix.question_line,
              label: context.l10n.commonHelp,
              ink: mushafColors.onReaderBar,
            ),
          ],
        ),
      ),
    );
  }
}

/// One row of [_OverflowMenuButton]'s menu: an icon and a label at a
/// comfortable 48dp — Material's own tap-target floor — rather than the
/// tighter default [PopupMenuItem] uses, so the menu holds up as well to a
/// thumb as the bar it drops from.
class _OverflowMenuItem extends PopupMenuItem<_OverflowAction> {
  _OverflowMenuItem({
    required _OverflowAction value,
    required IconData icon,
    required String label,
    required Color ink,
  }) : super(
         value: value,
         height: 48,
         child: Row(
           children: [
             Icon(icon, size: AppIconSize.small, color: ink),
             const SizedBox(width: AppSpacing.md),
             Text(
               label,
               style: TextStyle(color: ink, fontWeight: FontWeight.w500),
             ),
           ],
         ),
       );
}
