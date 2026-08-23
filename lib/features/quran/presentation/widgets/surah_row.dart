import 'package:flutter/material.dart';

import '../../../../core/theme/app_tokens.dart';
import '../../../../core/widgets/index_badge.dart';
import '../../domain/surah.dart';

/// A Surah entry in the index.
///
/// The row is two balanced columns either side of the numeral chip: the Latin
/// transliteration and its metadata reading left-to-right, the Arabic name and
/// its starting page reading right-to-left. The Arabic name is the Surah's
/// actual name, so it is set at the same weight as the transliteration rather
/// than demoted to a caption.
class SurahRow extends StatelessWidget {
  final Surah surah;
  final VoidCallback onTap;

  const SurahRow({super.key, required this.surah, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    // onSurfaceVariant, not a translucent onSurface: the scheme's own muted
    // ink holds 4.5:1 against the surface in both themes, an alpha does not.
    final muted = theme.textTheme.bodySmall?.copyWith(
      color: scheme.onSurfaceVariant,
    );
    final title = theme.textTheme.titleMedium;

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
              IndexBadge(number: surah.number),
              const SizedBox(width: AppSpacing.lg),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      surah.displayTitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: title?.copyWith(color: scheme.onSurface),
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      '${surah.revelationType.label} – ${surah.ayahCount} verses',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: muted,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    surah.arabicName,
                    // The name is Arabic; giving it its own direction keeps
                    // the glyphs ordered correctly however the row is laid
                    // out around it.
                    textDirection: TextDirection.rtl,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: title?.copyWith(color: scheme.onSurface),
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Text('Page ${surah.startPage}', style: muted),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
