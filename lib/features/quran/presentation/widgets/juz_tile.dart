import 'package:flutter/material.dart';
import 'package:flutter_remix/flutter_remix.dart';

import '../../../../core/theme/app_tokens.dart';
import '../../../../core/theme/mushaf_colors.dart';
import '../../../../core/utils/page_label.dart';
import '../../../../core/widgets/index_badge.dart';
import '../../domain/jalad.dart';
import '../../domain/juz.dart';
import '../../domain/maqra.dart';

/// One Juz' in the index: a header that opens the reader at the Juz' as a
/// whole, and its eight Maqra' laid out beneath it — each grouped under the
/// Jalad it opens in.
///
/// The Maqra' are always on screen, not behind a disclosure: a reader
/// choosing where to start a reading session is choosing among the Maqra',
/// not among the Juz', so hiding the very thing the index exists to offer
/// behind an extra tap was working against the index's own purpose. Once
/// visible, a Jalad label is worth a tap too — it is a page number
/// (`jalad.startPage`) as much as any Maqra' row is, and a reader reaching
/// for a whole volume should not have to hunt inside it for the Maqra' that
/// happens to open it.
class JuzTile extends StatelessWidget {
  final Juz juz;

  /// This Juz's eight Maqra', in Mushaf order. Empty renders the card without
  /// the Maqra' list — a database missing the Maqra' table still shows a
  /// usable Juz' index.
  final List<Maqra> maqraList;

  /// Resolves a Maqra's Jalad number to its name and page range, so the group
  /// label can be built without a second repository call per row.
  final Jalad? Function(int jaladNumber) jaladFor;

  /// Opens the reader on a specific page — a Maqra' or Jalad row inside this
  /// Juz'. Plain page navigation as far as Subac is concerned.
  final ValueChanged<int> onOpenPage;

  /// Opens the reader on this Juz' as a whole — the header row. A Subac
  /// session started from there begins at the Juz's opening verse.
  final ValueChanged<Juz> onOpenJuz;

  const JuzTile({
    super.key,
    required this.juz,
    required this.maqraList,
    required this.jaladFor,
    required this.onOpenPage,
    required this.onOpenJuz,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final mushaf = MushafColors.of(context);
    final hasMaqra = maqraList.isNotEmpty;

    return Material(
      color: scheme.surface,
      borderRadius: AppRadius.medium,
      clipBehavior: Clip.antiAlias,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          InkWell(
            onTap: () => onOpenJuz(juz),
            child: ColoredBox(
              color: mushaf.juzBand,
              child: ConstrainedBox(
                constraints: const BoxConstraints(
                  minHeight: AppSizes.indexRowHeight,
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.lg,
                    vertical: AppSpacing.md,
                  ),
                  child: Row(
                    children: [
                      IndexBadge(number: juz.number),
                      const SizedBox(width: AppSpacing.lg),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              "Juz' ${juz.number}",
                              style: theme.textTheme.titleMedium?.copyWith(
                                color: scheme.onSurface,
                              ),
                            ),
                            const SizedBox(height: AppSpacing.xs),
                            Text(
                              PageLabel.range(juz.startPage, juz.endPage),
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: scheme.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          if (hasMaqra)
            _MaqraList(
              maqraList: maqraList,
              jaladFor: jaladFor,
              onOpenPage: onOpenPage,
            ),
        ],
      ),
    );
  }
}

/// The eight Maqra' of one Juz', grouped into runs that share a Jalad.
///
/// Five Juz' in six spend their whole eight Maqra' in one volume, so the
/// common case renders a single group label rather than repeating the same
/// Jalad name on every row; a Juz' whose Jalad changes partway through gets a
/// second label at the Maqra' where the new volume opens — the moment the
/// hierarchy actually has something to say.
class _MaqraList extends StatelessWidget {
  final List<Maqra> maqraList;
  final Jalad? Function(int jaladNumber) jaladFor;
  final ValueChanged<int> onOpenPage;

  const _MaqraList({
    required this.maqraList,
    required this.jaladFor,
    required this.onOpenPage,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    // Runs of indices into maqraList that share one Jalad, in Mushaf order.
    final groups = <List<int>>[];
    for (var i = 0; i < maqraList.length; i++) {
      final sameAsLast =
          groups.isNotEmpty &&
          maqraList[groups.last.first].jaladNumber == maqraList[i].jaladNumber;
      if (sameAsLast) {
        groups.last.add(i);
      } else {
        groups.add([i]);
      }
    }

    return DecoratedBox(
      decoration: BoxDecoration(
        border: Border(
          top: BorderSide(color: scheme.outlineVariant.withValues(alpha: 0.5)),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.only(bottom: AppSpacing.xs),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final group in groups) ...[
              _JaladLabel(
                jalad: jaladFor(maqraList[group.first].jaladNumber),
                onOpenPage: onOpenPage,
              ),
              for (final index in group)
                _MaqraRow(
                  // The count a reader actually goes by — "the third maqra'
                  // of this juz'" — not the Maqra's Mushaf-wide number.
                  position: index + 1,
                  maqra: maqraList[index],
                  onTap: () => onOpenPage(maqraList[index].startPage),
                ),
            ],
          ],
        ),
      ),
    );
  }
}

/// The volume a group of Maqra' opens in — a small tinted chip, sized like a
/// label rather than a full section header since it names one word inside a
/// Juz' that has already introduced itself, but tappable like every other
/// row here: it opens the reader on [Jalad.startPage], the same way a Maqra'
/// row opens on its own.
class _JaladLabel extends StatelessWidget {
  final Jalad? jalad;
  final ValueChanged<int> onOpenPage;

  const _JaladLabel({required this.jalad, required this.onOpenPage});

  @override
  Widget build(BuildContext context) {
    final jalad = this.jalad;
    // Only unreachable against a database built before the Jalad table
    // existed; the Maqra' below it still render, just without the tag.
    if (jalad == null) return const SizedBox.shrink();

    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;

    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.md,
        AppSpacing.lg,
        AppSpacing.xs,
      ),
      child: Align(
        alignment: AlignmentDirectional.centerStart,
        child: Material(
          // The same tint formula as AccentTile, so this chip and the
          // numeral badges above it read as the same accent family.
          color: scheme.primary.withValues(alpha: isDark ? 0.18 : 0.10),
          borderRadius: AppRadius.small,
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () => onOpenPage(jalad.startPage),
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.sm,
                vertical: 3,
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    FlutterRemix.book_open_line,
                    size: 13,
                    color: scheme.primary,
                  ),
                  const SizedBox(width: AppSpacing.xs),
                  Text(
                    'Jalad ${jalad.name}',
                    style: theme.textTheme.labelLarge?.copyWith(
                      color: scheme.primary,
                      fontSize: 12,
                    ),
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

/// One Maqra', numbered within its own Juz' and stating the pages it runs
/// across. Tapping it opens the reader on the page it begins.
class _MaqraRow extends StatelessWidget {
  final int position;
  final Maqra maqra;
  final VoidCallback onTap;

  const _MaqraRow({
    required this.position,
    required this.maqra,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return InkWell(
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: AppSizes.minTapTarget),
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.lg,
            vertical: AppSpacing.sm,
          ),
          child: Row(
            children: [
              SizedBox(
                width: AppSpacing.xxl,
                child: Text(
                  '$position',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.labelLarge?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Text(
                  "Maqra' $position",
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodyLarge?.copyWith(
                    color: scheme.onSurface,
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Text(
                PageLabel.range(maqra.startPage, maqra.endPage),
                style: theme.textTheme.bodySmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(width: AppSpacing.xs),
              Icon(
                FlutterRemix.arrow_right_s_line,
                size: 18,
                color: scheme.onSurfaceVariant,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
