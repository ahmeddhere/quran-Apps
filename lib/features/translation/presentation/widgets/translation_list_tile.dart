import 'package:flutter/material.dart';
import 'package:flutter_remix/flutter_remix.dart';

import '../../../../core/theme/app_tokens.dart';
import '../../../../core/widgets/edition_badge.dart';
import '../../../../l10n/l10n.dart';
import '../../domain/translation_edition.dart';

/// One row of the translation picker: a language badge, the translator's title,
/// and a check when it is the edition currently being read.
class TranslationListTile extends StatelessWidget {
  final TranslationEdition edition;
  final bool isSelected;
  final VoidCallback onTap;

  const TranslationListTile({
    super.key,
    required this.edition,
    required this.isSelected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final badge = edition.languageIso.isEmpty
        ? '??'
        : edition.languageIso
              .substring(0, edition.languageIso.length.clamp(0, 3))
              .toUpperCase();

    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(
        AppSpacing.lg,
        AppSpacing.xs,
        AppSpacing.lg,
        AppSpacing.xs,
      ),
      child: Material(
        color: isSelected
            ? scheme.primary.withValues(alpha: 0.10)
            : Colors.transparent,
        borderRadius: AppRadius.medium,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.md,
              vertical: AppSpacing.md,
            ),
            child: Row(
              children: [
                EditionBadge(code: badge, selected: isSelected),
                const SizedBox(width: AppSpacing.lg),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        edition.name,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleSmall?.copyWith(
                          color: scheme.onSurface,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        edition.subtitle ??
                            (edition.isRtl
                                ? context.l10n.commonRightToLeft(
                                    edition.language,
                                  )
                                : edition.language),
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: AppSpacing.md),
                Icon(
                  isSelected
                      ? FlutterRemix.checkbox_circle_fill
                      : FlutterRemix.radio_button_line,
                  size: AppIconSize.listInline,
                  color: isSelected ? scheme.primary : scheme.outlineVariant,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
