import 'package:flutter/material.dart';
import 'package:flutter_remix/flutter_remix.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_tokens.dart';

/// One Aadhan in the maqam list: play button, its maqam name, choose mark.
/// The play button and the rest of the row are separate targets: one
/// listens, the other chooses.
class AdhanVoiceRow extends StatelessWidget {
  final String title;
  final String subtitle;
  final bool selected;
  final bool playing;
  final Stream<double>? progress;
  final String playLabel;
  final String stopLabel;
  final VoidCallback? onPlay;
  final VoidCallback onSelect;

  const AdhanVoiceRow({
    super.key,
    required this.title,
    required this.subtitle,
    required this.selected,
    required this.playing,
    required this.progress,
    required this.playLabel,
    required this.stopLabel,
    required this.onPlay,
    required this.onSelect,
  });

  /// Where the text — and the hairline between rows — starts.
  static const double textIndent =
      AppSpacing.sm + AppSizes.minTapTarget + AppSpacing.sm;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final colors = AppColors.of(context);

    return Semantics(
      selected: selected,
      inMutuallyExclusiveGroup: true,
      child: AnimatedContainer(
        duration: AppMotion.duration(context, AppMotion.fast),
        curve: Curves.easeOut,
        color: selected ? colors.tint : Colors.transparent,
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            onTap: onSelect,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 68),
              child: Padding(
                padding: const EdgeInsetsDirectional.fromSTEB(
                  AppSpacing.sm,
                  AppSpacing.sm,
                  AppSpacing.lg,
                  AppSpacing.sm,
                ),
                child: Row(
                  children: [
                    _PlayButton(
                      playing: playing,
                      progress: progress,
                      label: playing ? stopLabel : playLabel,
                      onPressed: onPlay,
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            title,
                            style: theme.textTheme.bodyLarge?.copyWith(
                              color: scheme.onSurface,
                              fontWeight: selected
                                  ? FontWeight.w700
                                  : FontWeight.w500,
                            ),
                          ),
                          if (subtitle.isNotEmpty) ...[
                            const SizedBox(height: 2),
                            Text(
                              subtitle,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: scheme.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(width: AppSpacing.md),
                    _CheckMark(selected: selected),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The listen button: a quiet outlined circle at rest; while its sample
/// plays it fills, shows stop, and a thin ring traces the time played.
class _PlayButton extends StatelessWidget {
  final bool playing;
  final Stream<double>? progress;
  final String label;
  final VoidCallback? onPressed;

  const _PlayButton({
    required this.playing,
    required this.progress,
    required this.label,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final colors = AppColors.of(context);
    final fast = AppMotion.duration(context, AppMotion.fast);

    return Tooltip(
      message: label,
      child: Semantics(
        button: true,
        label: label,
        child: InkResponse(
          onTap: onPressed,
          radius: AppSizes.minTapTarget / 2,
          child: SizedBox.square(
            dimension: AppSizes.minTapTarget,
            child: Stack(
              alignment: Alignment.center,
              children: [
                AnimatedContainer(
                  duration: fast,
                  curve: Curves.easeOut,
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: playing ? colors.actionFill : Colors.transparent,
                    border: Border.all(
                      color: playing ? colors.actionFill : scheme.outline,
                      width: 1.5,
                    ),
                  ),
                ),
                if (playing && progress != null)
                  SizedBox.square(
                    dimension: 44,
                    child: StreamBuilder<double>(
                      stream: progress,
                      builder: (context, snap) => CircularProgressIndicator(
                        value: snap.data ?? 0,
                        strokeWidth: 2,
                        color: colors.accent,
                        backgroundColor: scheme.outlineVariant,
                      ),
                    ),
                  ),
                AnimatedSwitcher(
                  duration: fast,
                  transitionBuilder: (child, a) => FadeTransition(
                    opacity: a,
                    child: ScaleTransition(
                      scale: Tween(begin: 0.8, end: 1.0).animate(a),
                      child: child,
                    ),
                  ),
                  child: Icon(
                    playing ? FlutterRemix.stop_fill : FlutterRemix.play_fill,
                    key: ValueKey(playing),
                    size: AppIconSize.small,
                    color: playing ? colors.onActionFill : scheme.onSurface,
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

/// The choose mark: an empty ring, or a filled circle with a check that
/// grows in when the row is chosen.
class _CheckMark extends StatelessWidget {
  final bool selected;

  const _CheckMark({required this.selected});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final colors = AppColors.of(context);
    final fast = AppMotion.duration(context, AppMotion.fast);
    return AnimatedContainer(
      duration: fast,
      curve: Curves.easeOut,
      width: 24,
      height: 24,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: selected ? colors.accent : Colors.transparent,
        border: Border.all(
          color: selected ? colors.accent : scheme.outline,
          width: 1.5,
        ),
      ),
      child: AnimatedScale(
        scale: selected ? 1 : 0.6,
        duration: fast,
        curve: AppMotion.enter,
        child: AnimatedOpacity(
          opacity: selected ? 1 : 0,
          duration: fast,
          child: Icon(
            FlutterRemix.check_line,
            size: 16,
            color: colors.onAccent,
          ),
        ),
      ),
    );
  }
}
