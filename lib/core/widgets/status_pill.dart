import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_tokens.dart';

/// What a [StatusPill] is saying, which decides its colour.
enum StatusTone {
  /// The interface's own green — "on", "active", "today".
  primary,

  /// Gold — a marker of position or rank rather than state.
  accent,

  /// No hue — a plain descriptive tag ("Page", "Juz'", "1.5×").
  neutral,
  success,
  warning,
  error,
}

/// The app's one small label-in-a-capsule: "On" on a tool, "Active" on a
/// session, "Today" on a calendar day, a reading mode, a playback speed.
///
/// Every one of these used to be its own [Container] with its own padding,
/// radius, size and weight; this keeps them one shape at one type size, so a
/// tag reads as a tag on every screen.
class StatusPill extends StatelessWidget {
  final String label;
  final StatusTone tone;

  /// Solid fill with inverse ink, for a state that has to be noticed. False
  /// (the default) is a tint of the tone with the tone as ink — enough to
  /// mark a row without shouting down a list.
  final bool filled;

  const StatusPill({
    super.key,
    required this.label,
    this.tone = StatusTone.neutral,
    this.filled = false,
  });

  /// (ink, ink-on) for [tone].
  (Color, Color) _colors(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final status = AppColors.of(context);
    return switch (tone) {
      StatusTone.primary => (scheme.primary, scheme.onPrimary),
      StatusTone.accent => (scheme.secondary, scheme.onSecondary),
      StatusTone.neutral => (scheme.onSurfaceVariant, scheme.surface),
      StatusTone.success => (status.success, status.onSuccess),
      StatusTone.warning => (status.warning, status.onWarning),
      StatusTone.error => (scheme.error, scheme.onError),
    };
  }

  @override
  Widget build(BuildContext context) {
    final (ink, onInk) = _colors(context);
    // A filled primary pill is a filled control like a button: it takes the
    // action fill (navy by day, the active navy at night) rather than
    // `primary`, which at night is the off-white ink.
    final tokens = AppColors.of(context);
    final primaryFilled = filled && tone == StatusTone.primary;
    final background = primaryFilled
        ? tokens.actionFill
        : filled
        ? ink
        : ink.withValues(
            alpha: tone == StatusTone.neutral
                ? AppOpacity.subtleFill * 1.5
                : AppOpacity.accentWash(context),
          );
    return DecoratedBox(
      decoration: BoxDecoration(
        color: background,
        borderRadius: AppRadius.small,
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.sm,
          vertical: 2,
        ),
        child: Text(
          label,
          maxLines: 1,
          style: Theme.of(context).textTheme.labelSmall?.copyWith(
            color: primaryFilled
                ? tokens.onActionFill
                : filled
                ? onInk
                : ink,
          ),
        ),
      ),
    );
  }
}
