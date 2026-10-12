import 'package:flutter/material.dart';

import '../../../../core/theme/app_tokens.dart';

/// The current dhikr's progress, as a ring with the count at its centre —
/// purely a display, not its own tap target. The reading screen's whole
/// bottom region is one tap/swipe zone (count on tap, move to the next or
/// previous dhikr on a swipe); this ring just shows where that count
/// stands, front and centre in that same zone.
///
/// [target] is null for the handful of duas hisnmuslim.com itself leaves
/// with no specified repeat count — the ring then shows a plain running
/// tally with an empty (rather than filling) track, since there is
/// nothing to measure progress against.
class AdkarDhikrRing extends StatelessWidget {
  final int count;
  final int? target;

  const AdkarDhikrRing({super.key, required this.count, required this.target});

  static const double _diameter = 148;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final target = this.target;
    final complete = target != null && count >= target;
    final progress = target == null
        ? 0.0
        : target <= 0
        ? 1.0
        : (count / target).clamp(0.0, 1.0);
    final ringColor = complete ? scheme.tertiary : scheme.primary;

    return SizedBox(
      width: _diameter,
      height: _diameter,
      child: Stack(
        alignment: Alignment.center,
        children: [
          SizedBox(
            width: _diameter,
            height: _diameter,
            child: TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: progress),
              duration: AppMotion.duration(context, AppMotion.slow),
              curve: AppMotion.enter,
              builder: (context, value, _) => CircularProgressIndicator(
                value: value,
                strokeWidth: 6,
                strokeCap: StrokeCap.round,
                backgroundColor: scheme.surfaceContainerHighest,
                valueColor: AlwaysStoppedAnimation<Color>(ringColor),
              ),
            ),
          ),
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                '$count',
                style: theme.textTheme.headlineMedium?.copyWith(
                  fontWeight: FontWeight.w800,
                  color: complete ? scheme.tertiary : scheme.primary,
                ),
              ),
              if (target != null)
                Text(
                  '/ $target',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
