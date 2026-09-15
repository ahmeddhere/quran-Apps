import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../../../../core/theme/app_tokens.dart';

/// Floating headphone + auto-scroll button pair shown side by side,
/// bottom-right of the Mushaf page, in sync with the reader's chrome (top
/// bar / bottom nav) — the same tap that reveals those bars reveals this
/// pair, and hiding the bars hides it too.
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
  });

  /// Show the pair when `true` (menu/bars visible); hide it when `false`.
  final bool visible;

  final VoidCallback onAudioTap;
  final VoidCallback onAutoScrollTap;

  static const _diameter = 48.0;
  static const _spacing = 9.0;
  static const _animationDuration = Duration(milliseconds: 200);

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;

    return IgnorePointer(
      ignoring: !visible,
      child: AnimatedSlide(
        duration: _animationDuration,
        curve: Curves.easeOut,
        offset: visible ? Offset.zero : const Offset(0, 0.15),
        child: AnimatedOpacity(
          duration: _animationDuration,
          curve: Curves.easeOut,
          opacity: visible ? 1 : 0,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              _QuickActionButton(
                svgAsset: 'assets/icon/headphone-fill.svg',
                semanticLabel: 'Toggle audio player',
                background: primary,
                diameter: _diameter,
                onTap: onAudioTap,
              ),
              const SizedBox(width: _spacing),
              _QuickActionButton(
                svgAsset: 'assets/icon/arrow-down-double-fill.svg',
                semanticLabel: 'Toggle auto-scroll',
                background: primary,
                diameter: _diameter,
                onTap: onAutoScrollTap,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _QuickActionButton extends StatelessWidget {
  const _QuickActionButton({
    required this.svgAsset,
    required this.semanticLabel,
    required this.background,
    required this.diameter,
    required this.onTap,
  });

  final String svgAsset;
  final String semanticLabel;
  final Color background;
  final double diameter;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: semanticLabel,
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
              child: SvgPicture.asset(
                svgAsset,
                width: AppSpacing.xl,
                height: AppSpacing.xl,
                colorFilter: const ColorFilter.mode(
                  Colors.white,
                  BlendMode.srcIn,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
