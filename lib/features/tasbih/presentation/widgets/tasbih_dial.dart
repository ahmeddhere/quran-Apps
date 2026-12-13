import 'dart:math';

import 'package:flutter/material.dart';

import '../../../../core/theme/app_tokens.dart';
import '../../../../l10n/l10n.dart';

/// The large tap target: a ring of beads around the current count, styled
/// after a physical misbaha. Tap the centre or any bead to count up —
/// beads up to the current count light up, the way a physical misbaha's
/// counted beads sit apart from the rest — and long-press to undo a
/// misclick.
class TasbihDial extends StatelessWidget {
  static const _maxBeads = 33;

  final int count;
  final int target;
  final VoidCallback onTap;
  final VoidCallback onLongPress;

  const TasbihDial({
    super.key,
    required this.count,
    required this.target,
    required this.onTap,
    required this.onLongPress,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    // At most 33 beads, like a real misbaha — more than that and the ring
    // packs into a solid band. A bigger target (88, 100…) fills the 33
    // beads in proportion instead of one bead per tap.
    final beadCount = target.clamp(8, _maxBeads);
    final litBeads = target <= _maxBeads
        ? count
        : (count * beadCount / target).floor();

    return AspectRatio(
      aspectRatio: 1,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final size = constraints.biggest;
          return GestureDetector(
            onTap: onTap,
            onLongPress: onLongPress,
            behavior: HitTestBehavior.opaque,
            child: Stack(
              alignment: Alignment.center,
              children: [
                for (var i = 0; i < beadCount; i++)
                  _Bead(
                    index: i,
                    beadCount: beadCount,
                    dialSize: size,
                    filled: i < litBeads,
                    color: scheme.primary,
                    unfilledColor: scheme.outlineVariant,
                    onTap: onTap,
                  ),
                FractionallySizedBox(
                  widthFactor: 0.78,
                  heightFactor: 0.78,
                  child: Material(
                    shape: const CircleBorder(),
                    color: scheme.surface,
                    elevation: 1,
                    shadowColor: scheme.shadow.withValues(alpha: 0.2),
                    // Keep the number inside the square that fits in the
                    // circle (side = diameter / √2, a bit less for margin),
                    // and shrink it only when it would not fit, so 100, 999
                    // and larger counts never clip or spill past the ring.
                    child: Center(
                      child: SizedBox.square(
                        dimension: size.width * 0.78 * 0.68,
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Flexible(
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Text(
                                  '$count',
                                  maxLines: 1,
                                  softWrap: false,
                                  textAlign: TextAlign.center,
                                  style: theme.textTheme.displayMedium
                                      ?.copyWith(
                                    fontWeight: FontWeight.w800,
                                    color: scheme.onSurface,
                                    fontFeatures: const [
                                      FontFeature.tabularFigures(),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(height: AppSpacing.sm),
                            FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: AppSpacing.md,
                                  vertical: AppSpacing.xs,
                                ),
                                decoration: BoxDecoration(
                                  color: scheme.surfaceContainerHighest,
                                  borderRadius: AppRadius.small,
                                ),
                                child: Text(
                                  context.l10n.tasbihOfTarget(target),
                                  maxLines: 1,
                                  softWrap: false,
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    color: scheme.onSurfaceVariant,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

/// One bead on the ring — its own tap target (counting on tap, the same as
/// the dial's centre), positioned by trigonometry around the dial's edge,
/// and coloured in once the count reaches it.
class _Bead extends StatelessWidget {
  final int index;
  final int beadCount;
  final Size dialSize;
  final bool filled;
  final Color color;
  final Color unfilledColor;
  final VoidCallback onTap;

  const _Bead({
    required this.index,
    required this.beadCount,
    required this.dialSize,
    required this.filled,
    required this.color,
    required this.unfilledColor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final radius = dialSize.width / 2 - dialSize.width * 0.045;
    final beadDiameter = dialSize.width * 0.05;
    final angle = (2 * pi * index) / beadCount - pi / 2;
    final center = dialSize.center(Offset.zero);
    final beadCenter = center + Offset(cos(angle), sin(angle)) * radius;

    return Positioned(
      left: beadCenter.dx - beadDiameter,
      top: beadCenter.dy - beadDiameter,
      width: beadDiameter * 2,
      height: beadDiameter * 2,
      // Each bead's touch target is padded well past its drawn dot — a
      // ~5%-of-dial-width dot alone would be far under the 48dp minimum tap
      // target a finger can reliably hit.
      child: GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.translucent,
        child: Center(
          child: AnimatedContainer(
            duration: AppMotion.duration(context, AppMotion.fast),
            width: beadDiameter,
            height: beadDiameter,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: filled ? color : unfilledColor,
              boxShadow: filled
                  ? [
                      BoxShadow(
                        color: color.withValues(alpha: 0.5),
                        blurRadius: 4,
                      ),
                    ]
                  : null,
            ),
          ),
        ),
      ),
    );
  }
}
