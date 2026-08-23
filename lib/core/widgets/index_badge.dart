import 'package:flutter/material.dart';

import 'accent_tile.dart';

/// The numeral chip that opens every row of the index — a Surah's number, a
/// Juz' number, a bookmark's page.
///
/// Numerals set as plain text in a list of 114 rows are hard to scan: they
/// have no left edge to run the eye down. [AccentTile] gives the column that
/// edge, and sharing it with the menu keeps the two in step.
class IndexBadge extends StatelessWidget {
  final int number;

  const IndexBadge({super.key, required this.number});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return AccentTile(
      child: Text(
        '$number',
        // The tile is fixed width, so a three-digit number has to stay on one
        // line rather than push the row's text sideways.
        maxLines: 1,
        style: theme.textTheme.labelLarge?.copyWith(
          color: theme.colorScheme.primary,
        ),
      ),
    );
  }
}
