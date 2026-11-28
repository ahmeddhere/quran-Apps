import 'package:flutter/material.dart';

import '../../../../core/theme/app_tokens.dart';
import '../../../../l10n/l10n.dart';
import '../../domain/hadith.dart';
import '../hadith_takhrij.dart';

/// One row of a chapter's hadith list — a short preview (narrator, the
/// Arabic text first, then the English translation where there is one)
/// plus its reference and grading, matching `BookmarkListTile`'s general
/// shape rather than the numbered-badge index rows: a hadith list is read
/// top to bottom, not jumped into by number.
///
/// Every English [Text] here gets an explicit `textDirection: ltr` rather
/// than inheriting the screen's ambient rtl — several of these strings
/// (narrator names, translations) embed an Arabic character (the ﷺ glyph,
/// most often), and Unicode bidi reorders a whole line around an embedded
/// RTL run when the paragraph's own base direction is rtl, scrambling
/// English word order.
class HadithListTile extends StatelessWidget {
  final Hadith hadith;
  final VoidCallback onTap;

  /// The collection this hadith belongs to, shown beside its number — the
  /// number alone isn't unique across books (every collection has its own
  /// hadith 1), so a result list spanning books needs this to tell them
  /// apart.
  final String? bookName;

  const HadithListTile({
    super.key,
    required this.hadith,
    required this.onTap,
    this.bookName,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    // The same Arabic-first label the chapter list and reading page use,
    // falling back to the raw `reference` only for the rare hadith with no
    // number of its own.
    final label = [
      ?bookName,
      hadithNumberLine(hadith) ?? hadith.reference,
    ].join(' — ');

    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.xl,
          vertical: AppSpacing.md,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    label,
                    textDirection: TextDirection.rtl,
                    textAlign: TextAlign.right,
                    style: theme.textTheme.labelLarge?.copyWith(
                      color: scheme.primary,
                    ),
                  ),
                ),
                if (hadith.grade != null) _GradeChip(grade: hadith.grade!),
              ],
            ),
            if (hadith.narrator != null) ...[
              const SizedBox(height: AppSpacing.xs),
              Text(
                context.l10n.hadithNarratedBy(hadith.narrator!),
                textDirection: contentDirectionOf(hadith.narrator!),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                  fontStyle: FontStyle.italic,
                ),
              ),
            ],
            const SizedBox(height: AppSpacing.xs),
            Text(
              hadith.arabicText,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              textDirection: TextDirection.rtl,
              textAlign: TextAlign.right,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: scheme.onSurface,
              ),
            ),
            if (hadith.translationText != null) ...[
              const SizedBox(height: AppSpacing.xs),
              Text(
                hadith.translationText!,
                textDirection: TextDirection.ltr,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _GradeChip extends StatelessWidget {
  final String grade;

  const _GradeChip({required this.grade});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return DecoratedBox(
      decoration: BoxDecoration(
        color: scheme.tertiaryContainer,
        borderRadius: AppRadius.small,
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.sm,
          vertical: 2,
        ),
        child: Text(
          grade,
          textDirection: contentDirectionOf(grade),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: Theme.of(
            context,
          ).textTheme.labelSmall?.copyWith(color: scheme.onTertiaryContainer),
        ),
      ),
    );
  }
}
