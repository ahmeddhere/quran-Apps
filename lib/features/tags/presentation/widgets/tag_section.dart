import 'package:flutter/material.dart';
import 'package:flutter_remix/flutter_remix.dart';

import '../../../../core/theme/app_tokens.dart';
import '../../../../core/widgets/accent_tile.dart';
import '../../../../l10n/l10n.dart';
import '../../../bookmarks/domain/page_bookmark_factory.dart';
import '../../../quran/domain/quran_metadata_repository.dart';
import '../../domain/ayah_tag.dart';
import '../../domain/tag.dart';
import 'ayah_tag_list_tile.dart';

/// One tag as a collapsible section of the "Ayah Bookmarks" list: its name
/// and how many ayahs it carries while collapsed, every one of those ayahs —
/// each still its own bookmark, tap to open, swipe or ✕ to untag — once
/// expanded.
///
/// A [Tag] icon (`sell_outlined`) marks the section header rather than the
/// bookmark glyph the rows underneath still carry: the header is a tag first,
/// a group of bookmarks second, and the two glyphs together say so at a
/// glance rather than making every row look the same as the "Last page" list
/// above it.
class TagSection extends StatelessWidget {
  final Tag tag;
  final List<AyahTag> ayahs;
  final QuranMetadataRepository metadata;
  final ValueChanged<int> onOpenPage;
  final ValueChanged<AyahTag> onRemoveAyah;
  final VoidCallback onDeleteTag;

  const TagSection({
    super.key,
    required this.tag,
    required this.ayahs,
    required this.metadata,
    required this.onOpenPage,
    required this.onRemoveAyah,
    required this.onDeleteTag,
  });

  String _subtitle(AppLocalizations l10n) {
    if (ayahs.isEmpty) return l10n.tagsNoAyahsYet;
    return l10n.tagsAyahCount(ayahs.length);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Theme(
      // ExpansionTile draws its own top/bottom divider by default; nothing
      // else in this list has one, so this keeps the section from acquiring a
      // rule its siblings don't carry.
      data: theme.copyWith(dividerColor: Colors.transparent),
      child: ExpansionTile(
        // 48dp — AppSizes.minTapTarget — clears the row itself; the header
        // as a whole is comfortably past it already via its own padding.
        leading: AccentTile(
          child: Icon(
            FlutterRemix.price_tag_3_line,
            size: AppIconSize.listInline,
            color: scheme.primary,
          ),
        ),
        title: Text(tag.name, style: theme.textTheme.titleMedium),
        subtitle: Text(
          _subtitle(context.l10n),
          style: theme.textTheme.bodySmall?.copyWith(
            color: scheme.onSurfaceVariant,
          ),
        ),
        childrenPadding: EdgeInsets.zero,
        children: [
          if (ayahs.isEmpty)
            Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(
                AppSpacing.xl,
                AppSpacing.sm,
                AppSpacing.xl,
                AppSpacing.md,
              ),
              child: Text(
                context.l10n.tagsNoAyahsTagged,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
            )
          else
            for (final ayahTag in ayahs)
              AyahTagListTile(
                key: ValueKey(
                  'section_ayah_${tag.id}_${ayahTag.surahId}_${ayahTag.ayahNumber}',
                ),
                ayahTag: ayahTag,
                surah: PageBookmarkFactory.surahFor(ayahTag.surahId, metadata),
                onTap: () => onOpenPage(ayahTag.pageNumber),
                onRemove: () => onRemoveAyah(ayahTag),
              ),
          Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(
              AppSpacing.lg,
              0,
              AppSpacing.sm,
              AppSpacing.sm,
            ),
            child: Align(
              alignment: AlignmentDirectional.centerEnd,
              child: TextButton.icon(
                onPressed: onDeleteTag,
                icon: const Icon(
                  FlutterRemix.delete_bin_line,
                  size: AppIconSize.small,
                ),
                label: Text(context.l10n.tagsDeleteTag),
                style: TextButton.styleFrom(foregroundColor: scheme.error),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
