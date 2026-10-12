import 'package:flutter/material.dart';

import '../theme/app_tokens.dart';

/// A short code (a language's ISO letters, "??" when unknown) in an accent
/// disc — the circular cousin of [AccentTile], for rows that name a
/// translation edition rather than number a Surah.
class EditionBadge extends StatelessWidget {
  final String code;
  final bool selected;

  const EditionBadge({super.key, required this.code, this.selected = false});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return AnimatedContainer(
      duration: AppMotion.duration(context, AppMotion.fast),
      curve: AppMotion.enter,
      width: AppSizes.editionBadge,
      height: AppSizes.editionBadge,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: scheme.primary.withValues(
          alpha: AppOpacity.accentWash(context, selected: selected),
        ),
      ),
      child: Text(
        code,
        maxLines: 1,
        style: theme.textTheme.labelSmall?.copyWith(color: scheme.primary),
      ),
    );
  }
}
