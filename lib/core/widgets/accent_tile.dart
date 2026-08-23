import 'package:flutter/material.dart';

import '../theme/app_tokens.dart';

/// The app's tinted square: a wash of the accent behind a numeral or a glyph.
///
/// It is the one shape that marks "this is the thing the row is about" —
/// a Surah's number in the index, a page in the bookmarks, an action's icon in
/// a menu. Sharing it is what makes those three lists read as one system.
class AccentTile extends StatelessWidget {
  /// A numeral or an [Icon]. Centred, and expected to be small enough to sit
  /// inside [AppSizes.badge] without clipping.
  final Widget child;

  const AccentTile({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return SizedBox.square(
      dimension: AppSizes.badge,
      child: DecoratedBox(
        decoration: BoxDecoration(
          // A tint rather than a filled chip: repeated down a 114-row list, or
          // three times in a menu, a solid block of colour shouts. A wash
          // marks the column without competing with the labels beside it.
          color: theme.colorScheme.primary.withValues(
            alpha: isDark ? 0.18 : 0.10,
          ),
          borderRadius: AppRadius.small,
        ),
        child: Center(child: child),
      ),
    );
  }
}
