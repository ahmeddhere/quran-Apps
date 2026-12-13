import 'package:flutter/material.dart';

import '../../../../core/theme/app_tokens.dart';
import '../../../hadith/presentation/hadith_reader_colors.dart';

/// One row of the Adkar catalog — the same rounded, filled pill the Hadith
/// فهرس (`HadithTocScreen`'s `_ChapterPill`) uses, on the same paper, so
/// moving between a Dua list and a chapter list feels like one book.
///
/// Lays out in the interface's own direction: in Somali and English the
/// number sits on the left and the name beside it; in Arabic the whole row
/// mirrors. Favoriting lives in the reader's app bar (bookmark icon), not here. The topic's name is Arabic in
/// every language, so it is always *shaped* right-to-left, but it is aligned
/// to the row's start edge so it sits beside the number either way.
class AdkarCategoryRow extends StatelessWidget {
  final int number;
  final String name;
  final String subtitle;
  final VoidCallback onTap;

  const AdkarCategoryRow({
    super.key,
    required this.number,
    required this.name,
    required this.subtitle,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = HadithReaderColors.of(context);
    final nameAlign = Directionality.of(context) == TextDirection.rtl
        ? TextAlign.right
        : TextAlign.left;

    return Material(
      color: colors.chipFill,
      borderRadius: AppRadius.large,
      child: InkWell(
        onTap: onTap,
        borderRadius: AppRadius.large,
        child: Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(
            AppSpacing.lg,
            AppSpacing.md,
            AppSpacing.lg,
            AppSpacing.md,
          ),
          child: Row(
            children: [
              // Min width keeps 1–2 digit numbers aligned; the box grows so
              // 3-digit numbers (100+) never lose a digit at large font sizes.
              ConstrainedBox(
                constraints: const BoxConstraints(minWidth: 32),
                child: Text(
                  '$number',
                  textAlign: TextAlign.center,
                  maxLines: 1,
                  softWrap: false,
                  style: theme.textTheme.labelLarge?.copyWith(
                    color: colors.accent,
                    fontWeight: FontWeight.w700,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      name,
                      textDirection: TextDirection.rtl,
                      textAlign: nameAlign,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleSmall?.copyWith(
                        color: colors.onChipFill,
                        fontWeight: FontWeight.w600,
                        height: 1.5,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colors.onSurfaceMuted,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
