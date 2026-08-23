import 'package:flutter/material.dart';

import '../../../../core/theme/app_tokens.dart';
import '../../domain/reciter.dart';

/// One row of the reciter picker: the reciter's name, a muted bitrate tag —
/// the catalog carries more than one quality variant of some reciters under
/// the same name, and this is what tells those rows apart — and a check mark
/// when this is the selected reciter.
class ReciterListTile extends StatelessWidget {
  final Reciter reciter;
  final bool isSelected;
  final VoidCallback onTap;

  const ReciterListTile({
    super.key,
    required this.reciter,
    required this.isSelected,
    required this.onTap,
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
          padding: const EdgeInsetsDirectional.symmetric(
            horizontal: AppSpacing.xl,
          ),
          child: Row(
            children: [
              Expanded(
                child: Text.rich(
                  TextSpan(
                    style: theme.textTheme.titleMedium?.copyWith(
                      color: scheme.onSurface,
                    ),
                    children: [
                      TextSpan(text: reciter.name),
                      TextSpan(
                        text: '  ${reciter.bitrate}',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              if (isSelected)
                Icon(Icons.check, color: scheme.primary)
              else
                const SizedBox(width: 24),
            ],
          ),
        ),
      ),
    );
  }
}
