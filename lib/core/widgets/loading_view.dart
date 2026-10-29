import 'package:flutter/material.dart';

import '../theme/app_tokens.dart';
import 'progress_gauge.dart';

/// The app's one "still loading" body: the [ProgressGauge] ring turning,
/// centred in the space it is given, with an optional line beneath it.
///
/// Fades in after a short beat rather than appearing at once, so a load that
/// finishes quickly (most of them — the data is on the device) never flashes
/// a spinner for a single frame. The beat is the opening stretch of the fade's
/// own curve rather than a timer, so nothing is left pending if the load
/// finishes first.
class LoadingView extends StatelessWidget {
  final String? message;

  const LoadingView({super.key, this.message});

  /// The first ~150ms of the fade hold at zero.
  static const Duration _fade = Duration(milliseconds: 370);
  static const Curve _curve = Interval(0.4, 1, curve: Curves.easeOut);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: 1),
        duration: AppMotion.duration(context, _fade),
        curve: _curve,
        builder: (context, opacity, child) =>
            Opacity(opacity: opacity, child: child),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ProgressGauge(
              value: null,
              size: 40,
              strokeWidth: 4,
              color: theme.colorScheme.primary,
            ),
            if (message != null) ...[
              const SizedBox(height: AppSpacing.lg),
              Text(
                message!,
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// A spinner sized to sit inside a button or beside a row's label.
class InlineSpinner extends StatelessWidget {
  /// Determinate progress, 0..1, or null for indeterminate.
  final double? value;
  final Color? color;

  const InlineSpinner({super.key, this.value, this.color});

  @override
  Widget build(BuildContext context) {
    return SizedBox.square(
      dimension: AppSizes.inlineSpinner,
      child: ProgressGauge(
        value: value,
        size: AppSizes.inlineSpinner,
        color: color ?? Theme.of(context).colorScheme.primary,
        strokeWidth: AppSizes.inlineSpinnerStroke,
        showValue: false,
      ),
    );
  }
}
