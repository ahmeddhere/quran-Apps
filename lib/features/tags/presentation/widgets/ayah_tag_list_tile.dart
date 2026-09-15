import 'package:flutter/material.dart';
import 'package:flutter_remix/flutter_remix.dart';

import '../../../../core/theme/app_tokens.dart';
import '../../../../core/utils/relative_time.dart';
import '../../../../core/widgets/accent_tile.dart';
import '../../../quran/domain/surah.dart';
import '../../domain/ayah_tag.dart';

/// One tagged ayah inside a tag's own list: its Surah, Ayah and Page, tap to
/// open the reader there, swipe or ✕ to untag it.
///
/// Laid out as `BookmarkListTile`'s sibling — the two rows differ only in
/// what the trailing column names (a page for a bookmark, the same page here,
/// since a scanned Mushaf page is still the finest thing either row can point
/// the reader at).
class AyahTagListTile extends StatelessWidget {
  final AyahTag ayahTag;

  /// Resolved from the metadata cache by the list. Null when the database has
  /// no row for the ayah's Surah.
  final Surah? surah;

  final VoidCallback onTap;
  final VoidCallback onRemove;

  const AyahTagListTile({
    super.key,
    required this.ayahTag,
    required this.surah,
    required this.onTap,
    required this.onRemove,
  });

  String get _title => surah != null
      ? '${surah!.transliteration} — Ayah ${ayahTag.ayahNumber}'
      : 'Ayah ${ayahTag.ayahNumber}';

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final muted = theme.textTheme.bodySmall?.copyWith(
      color: scheme.onSurfaceVariant,
    );

    return Dismissible(
      key: ValueKey(
        'ayah_tag_${ayahTag.tagId}_${ayahTag.surahId}_${ayahTag.ayahNumber}',
      ),
      direction: DismissDirection.endToStart,
      onDismissed: (_) => onRemove(),
      background: _DismissBackground(scheme: scheme),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              minHeight: AppSizes.indexRowHeight,
            ),
            child: Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(
                AppSpacing.xl,
                AppSpacing.md,
                AppSpacing.sm,
                AppSpacing.md,
              ),
              child: Row(
                children: [
                  AccentTile(
                    child: Icon(
                      FlutterRemix.book_2_line,
                      size: 20,
                      color: scheme.primary,
                    ),
                  ),
                  const SizedBox(width: AppSpacing.lg),
                  Expanded(
                    child: MergeSemantics(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            _title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.titleMedium?.copyWith(
                              color: scheme.onSurface,
                            ),
                          ),
                          const SizedBox(height: AppSpacing.xs),
                          Text(
                            'Page ${ayahTag.pageNumber} · '
                            '${RelativeTime.format(ayahTag.createdAt)}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: muted,
                          ),
                        ],
                      ),
                    ),
                  ),
                  IconButton(
                    icon: const Icon(FlutterRemix.close_line),
                    iconSize: 20,
                    tooltip: 'Remove tag',
                    color: scheme.onSurfaceVariant,
                    onPressed: onRemove,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _DismissBackground extends StatelessWidget {
  final ColorScheme scheme;

  const _DismissBackground({required this.scheme});

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: scheme.errorContainer,
      child: Padding(
        padding: const EdgeInsetsDirectional.symmetric(
          horizontal: AppSpacing.xl,
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            Text(
              'Remove',
              style: Theme.of(
                context,
              ).textTheme.labelLarge?.copyWith(color: scheme.onErrorContainer),
            ),
            const SizedBox(width: AppSpacing.sm),
            Icon(FlutterRemix.delete_bin_line, color: scheme.onErrorContainer),
          ],
        ),
      ),
    );
  }
}
