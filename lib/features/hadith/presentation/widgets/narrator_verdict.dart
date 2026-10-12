import 'package:flutter/material.dart';

import '../../../../core/theme/app_palette.dart';
import '../../../../core/theme/app_tokens.dart';
import '../../domain/hadith_scholarly.dart';

/// The ink and fill for sunnah.com's reliability tier — the app's own
/// status colours: 1 trustworthy (success), 2 truthful (info), 3 unknown
/// (warning), 4–5 weak to accused (error).
({Color ink, Color fill}) narratorTierColors(BuildContext context, int? tier) {
  final night = Theme.of(context).brightness == Brightness.dark;
  return switch (tier) {
    1 =>
      night
          ? (
              ink: AppPalette.successNight,
              fill: AppPalette.successContainerNight,
            )
          : (ink: AppPalette.success, fill: AppPalette.successContainer),
    2 =>
      night
          ? (ink: AppPalette.infoNight, fill: AppPalette.nightElevated)
          : (ink: AppPalette.info, fill: AppPalette.infoContainer),
    3 =>
      night
          ? (
              ink: AppPalette.warningNight,
              fill: AppPalette.warningContainerNight,
            )
          : (ink: AppPalette.warning, fill: AppPalette.warningContainer),
    4 || 5 =>
      night
          ? (ink: AppPalette.errorNight, fill: AppPalette.errorContainerNight)
          : (ink: AppPalette.error, fill: AppPalette.errorContainer),
    _ =>
      night
          ? (ink: AppPalette.slateNight, fill: AppPalette.nightElevated)
          : (ink: AppPalette.slate, fill: AppPalette.mist),
  };
}

/// A narrator's jarh wa ta'dil verdict ("ثقة حافظ") as a tinted pill.
class NarratorVerdictBadge extends StatelessWidget {
  final NarratorProfile profile;
  final bool large;

  const NarratorVerdictBadge({
    super.key,
    required this.profile,
    this.large = false,
  });

  @override
  Widget build(BuildContext context) {
    final label = profile.reliabilityLabel;
    if (label == null) return const SizedBox.shrink();
    final colors = narratorTierColors(context, profile.reliabilityTier);
    final theme = Theme.of(context);
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: large ? AppSpacing.md : AppSpacing.sm,
        vertical: large ? AppSpacing.xs + 2 : AppSpacing.xs,
      ),
      decoration: BoxDecoration(
        color: colors.fill,
        borderRadius: AppRadius.pill,
      ),
      child: Text(
        label,
        style: (large ? theme.textTheme.titleSmall : theme.textTheme.labelLarge)
            ?.copyWith(color: colors.ink, fontWeight: FontWeight.w700),
      ),
    );
  }
}
