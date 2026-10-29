import 'package:flutter/material.dart';
import 'package:flutter_remix/flutter_remix.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../../../../core/theme/app_tokens.dart';
import '../../../../l10n/l10n.dart';

/// Floating headphone + auto-scroll button pair shown side by side,
/// bottom-right of the Mushaf page, in sync with the reader's chrome (top
/// bar / bottom nav) — the same tap that reveals those bars reveals this
/// pair, and hiding the bars hides it too. In landscape, where the top bar
/// and bottom nav are left out of the tree entirely, [showAudioButton] false
/// narrows this down to Auto Scroll alone.
///
/// Purely presentational: it owns no audio or scroll state itself and just
/// forwards taps to [onAudioTap] / [onAutoScrollTap], so it can be wired to
/// whatever the reader screen already uses for those without touching their
/// internals.
class ImmersiveQuickActions extends StatelessWidget {
  const ImmersiveQuickActions({
    super.key,
    required this.visible,
    required this.onAudioTap,
    required this.onAutoScrollTap,
    this.autoScrollActive = false,
    this.showAudioButton = true,
    this.audioTooltip,
    this.audioButtonKey,
    this.trailing,
  });

  /// Show the pair when `true` (menu/bars visible); hide it when `false`.
  final bool visible;

  final VoidCallback onAudioTap;

  /// Null leaves the auto-scroll button out — the Hadith reader, which has
  /// the headphone button alone.
  final VoidCallback? onAutoScrollTap;

  /// The headphone button's tooltip and label in place of "Play recitation"
  /// — the Hadith reader's "Listen to this hadith".
  final String? audioTooltip;

  final Key? audioButtonKey;

  /// False leaves the headphone button out entirely, rather than merely
  /// disabling it — landscape's own reduced chrome (see `QuranReaderScreen`)
  /// shows Auto Scroll alone.
  final bool showAudioButton;

  /// Whether an Auto Scroll session is currently running. While it is, the
  /// auto-scroll button swaps its chevron glyph for a pause glyph — the same
  /// tap that started the session now reads as "stop", rather than a second
  /// press of an unchanged icon leaving the reader to guess what it just
  /// did.
  final bool autoScrollActive;

  /// An extra control appended after the pair — Auto Scroll's own speed dial,
  /// shown only while a session is active. Null the rest of the time, so this
  /// row reads exactly as it always did outside a session.
  final Widget? trailing;

  static const _diameter = 48.0;
  static const _spacing = 9.0;
  static Duration _animationDuration(BuildContext context) =>
      AppMotion.duration(context, AppMotion.standard);

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;

    return IgnorePointer(
      ignoring: !visible,
      child: AnimatedSlide(
        duration: _animationDuration(context),
        curve: Curves.easeOut,
        offset: visible ? Offset.zero : const Offset(0, 0.15),
        child: AnimatedOpacity(
          duration: _animationDuration(context),
          curve: Curves.easeOut,
          opacity: visible ? 1 : 0,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (showAudioButton) ...[
                _QuickActionButton(
                  key: audioButtonKey,
                  svgAsset: 'assets/icon/headphone-fill.svg',
                  semanticLabel:
                      audioTooltip ?? context.l10n.readerToggleAudioPlayer,
                  tooltip: audioTooltip ?? context.l10n.readerPlayRecitation,
                  background: primary,
                  diameter: _diameter,
                  onTap: onAudioTap,
                ),
                if (onAutoScrollTap != null) const SizedBox(width: _spacing),
              ],
              if (onAutoScrollTap case final onAutoScrollTap?)
                _QuickActionButton(
                  svgAsset: autoScrollActive
                      ? null
                      : 'assets/icon/arrow-down-double-fill.svg',
                  icon: autoScrollActive ? FlutterRemix.pause_fill : null,
                  semanticLabel: autoScrollActive
                      ? context.l10n.readerStopAutoScroll
                      : context.l10n.readerStartAutoScroll,
                  tooltip: autoScrollActive
                      ? context.l10n.readerStopAutoScroll
                      : context.l10n.readerAutoScroll,
                  background: primary,
                  diameter: _diameter,
                  onTap: onAutoScrollTap,
                ),
              if (trailing case final trailing?) ...[
                const SizedBox(width: _spacing),
                trailing,
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _QuickActionButton extends StatelessWidget {
  const _QuickActionButton({
    super.key,
    this.svgAsset,
    this.icon,
    required this.semanticLabel,
    required this.tooltip,
    required this.background,
    required this.diameter,
    required this.onTap,
  }) : assert(
         (svgAsset == null) != (icon == null),
         'exactly one of svgAsset or icon must be given',
       );

  /// The app's own SVG glyph — exactly one of this and [icon] is given.
  final String? svgAsset;

  /// A font-icon glyph, for a state ([ImmersiveQuickActions.autoScrollActive])
  /// with no SVG asset of its own yet.
  final IconData? icon;

  final String semanticLabel;

  /// A short word or two naming what the button does, shown on long-press
  /// or pointer hover — a screen reader already gets [semanticLabel], but a
  /// sighted reader glancing at a plain circle with a headphone or a chevron
  /// on it has no such hint, which is exactly what made two look-alike FABs
  /// ambiguous.
  final String tooltip;
  final Color background;
  final double diameter;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    // The ink paired with [background] (always the scheme's primary), rather
    // than fixed white — white on dark mode's light primary is barely there.
    final foreground = Theme.of(context).colorScheme.onPrimary;
    return Semantics(
      button: true,
      label: semanticLabel,
      child: Tooltip(
        message: tooltip,
        child: Material(
          color: background,
          shape: const CircleBorder(),
          elevation: 3,
          shadowColor: Colors.black.withValues(alpha: 0.4),
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: onTap,
            child: SizedBox(
              width: diameter,
              height: diameter,
              child: Center(
                child: svgAsset != null
                    ? SvgPicture.asset(
                        svgAsset!,
                        width: AppSpacing.xl,
                        height: AppSpacing.xl,
                        colorFilter: ColorFilter.mode(
                          foreground,
                          BlendMode.srcIn,
                        ),
                      )
                    : Icon(icon, size: AppSpacing.xl, color: foreground),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
