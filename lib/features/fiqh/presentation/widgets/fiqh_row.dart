import 'package:flutter/material.dart';

import '../../../../core/theme/app_tokens.dart';
import '../../../../core/theme/directional_icons.dart';
import '../../../../l10n/l10n.dart';
import '../../../hadith/presentation/hadith_reader_colors.dart';

/// One row of the Fiqh screens — a level on the levels screen, a book on a
/// level's own list. The same rounded, filled pill the Hadith books, the
/// Fahras and the Adkar catalog use (see `AdkarCategoryRow`), so the Fiqh tab
/// reads as one more index of the same app.
///
/// Lays out in the interface's own direction: the number at the start edge,
/// [title] beside it, and — when [showChevron] — a chevron at the end cueing
/// that the row leads to another list. An Arabic [title] (a book's name) is
/// always *shaped* right-to-left but aligned to the row's start edge, so it
/// sits beside its number in every language.
class FiqhRow extends StatelessWidget {
  final int number;
  final String title;
  final String? subtitle;
  final bool showChevron;
  final VoidCallback onTap;

  const FiqhRow({
    super.key,
    required this.number,
    required this.title,
    required this.onTap,
    this.subtitle,
    this.showChevron = false,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = HadithReaderColors.of(context);
    final startAlign = Directionality.of(context) == TextDirection.rtl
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
            AppSpacing.md,
            AppSpacing.md,
          ),
          child: Row(
            children: [
              // Min width keeps short numbers aligned; grows for 100+.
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
                      title,
                      textDirection: contentDirectionOf(title),
                      textAlign: startAlign,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      // The Hadith index cards' size, so every list in the app
                      // reads at the same scale.
                      style: theme.textTheme.titleMedium?.copyWith(
                        color: colors.onChipFill,
                        fontSize: 18,
                        fontWeight: FontWeight.w600,
                        height: 1.5,
                      ),
                    ),
                    if (subtitle case final text?) ...[
                      const SizedBox(height: 2),
                      Text(
                        text,
                        style: theme.textTheme.bodyLarge?.copyWith(
                          color: colors.onSurfaceMuted,
                          fontSize: 17,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              if (showChevron)
                Icon(
                  DirectionalIcons.forwardChevron,
                  color: colors.onSurfaceMuted,
                ),
            ],
          ),
        ),
      ),
    );
  }
}
