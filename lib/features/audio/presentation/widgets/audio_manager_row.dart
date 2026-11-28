import 'package:flutter/material.dart';

import '../../../../core/theme/app_tokens.dart';
import '../../../../core/theme/directional_icons.dart';
import 'circular_status_icon.dart';

/// One row of the Audio Manager's lists — a category, a reciter or a tafsir
/// sheikh: a status icon, filled once something of it is downloaded, a title,
/// a line saying how much, and a chevron when it opens another list.
class AudioManagerRow extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final bool hasDownloads;
  final double? progress;
  final bool showChevron;
  final VoidCallback? onTap;

  const AudioManagerRow({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
    this.hasDownloads = false,
    this.progress,
    this.showChevron = true,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return InkWell(
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: AppSizes.indexRowHeight),
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.xl,
            vertical: AppSpacing.md,
          ),
          child: Row(
            children: [
              CircularStatusIcon(
                icon: icon,
                background: hasDownloads
                    ? scheme.primary
                    : scheme.primaryContainer,
                foreground: hasDownloads
                    ? scheme.onPrimary
                    : scheme.onPrimaryContainer,
                progress: progress,
              ),
              const SizedBox(width: AppSpacing.lg),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleMedium?.copyWith(
                        color: scheme.onSurface,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              if (showChevron)
                Icon(
                  DirectionalIcons.forwardChevron,
                  color: scheme.onSurfaceVariant,
                ),
            ],
          ),
        ),
      ),
    );
  }
}
