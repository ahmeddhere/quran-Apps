import 'package:flutter/material.dart';
import 'package:flutter_remix/flutter_remix.dart';

import '../../../../core/theme/app_tokens.dart';
import '../../../../l10n/l10n.dart';
import '../../../hadith/presentation/hadith_reader_colors.dart';

/// One row of the Adkar catalog — the same rounded, filled pill the Hadith
/// فهرس (`HadithTocScreen`'s `_ChapterPill`) uses, on the same paper, so
/// moving between a Dua list and a chapter list feels like one book.
///
/// Lays out in the interface's own direction: in Somali and English the
/// number sits on the left, the name beside it and the star at the far
/// right; in Arabic the whole row mirrors. The topic's name is Arabic in
/// every language, so it is always *shaped* right-to-left, but it is aligned
/// to the row's start edge so it sits beside the number either way.
class AdkarCategoryRow extends StatelessWidget {
  final int number;
  final String name;
  final String subtitle;
  final bool favorite;
  final VoidCallback onTap;
  final VoidCallback onToggleFavorite;

  const AdkarCategoryRow({
    super.key,
    required this.number,
    required this.name,
    required this.subtitle,
    required this.favorite,
    required this.onTap,
    required this.onToggleFavorite,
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
            AppSpacing.xs,
            AppSpacing.md,
          ),
          child: Row(
            children: [
              SizedBox(
                width: 32,
                child: Text(
                  '$number',
                  textAlign: TextAlign.center,
                  maxLines: 1,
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
              IconButton(
                icon: Icon(
                  favorite ? FlutterRemix.star_fill : FlutterRemix.star_line,
                  color: favorite ? colors.accent : colors.onSurfaceMuted,
                ),
                tooltip: favorite
                    ? context.l10n.adkarUnfavorite
                    : context.l10n.adkarFavorite,
                onPressed: onToggleFavorite,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
