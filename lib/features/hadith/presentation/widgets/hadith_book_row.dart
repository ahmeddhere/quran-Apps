import 'package:flutter/material.dart';
import 'package:flutter_remix/flutter_remix.dart';

import '../../../../core/theme/app_tokens.dart';
import '../../../../core/widgets/index_badge.dart';

/// One row of the Nine Books list — modelled on `AdkarCategoryRow`: the same
/// numbered [IndexBadge] every index-style list in the app opens with.
/// Arabic name only, no English subtitle — this feature reads Arabic-first
/// throughout.
class HadithBookRow extends StatelessWidget {
  /// The book's own number — `hadith_books.sort_order`, not its list index.
  final int number;
  final String nameAr;
  final VoidCallback onTap;

  const HadithBookRow({
    super.key,
    required this.number,
    required this.nameAr,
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
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.xl,
            vertical: AppSpacing.md,
          ),
          child: Row(
            // No explicit textDirection: this reads off the screen's ambient
            // RTL Directionality (see HadithScreen), which is what puts the
            // badge on the right and reverses the row automatically.
            children: [
              IndexBadge(number: number),
              const SizedBox(width: AppSpacing.lg),
              Expanded(
                child: Text(
                  nameAr,
                  textDirection: TextDirection.rtl,
                  textAlign: TextAlign.right,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.titleMedium?.copyWith(
                    color: scheme.onSurface,
                  ),
                ),
              ),
              // Left, not right: "forward" (deeper into the list) reads
              // leftward once the row itself is right-to-left.
              Icon(
                FlutterRemix.arrow_left_s_line,
                color: scheme.onSurfaceVariant,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
