import 'package:flutter/material.dart';

import '../theme/app_tokens.dart';

/// The small overline that names a group of rows in a list or sheet —
/// "Downloaded", "Available", "Quick actions".
///
/// Set in sentence case in `titleSmall`'s weight and the muted slate — a
/// quiet label rather than an all-caps tracked eyebrow, which shouts over
/// the rows it names and pulls Arabic's joined letters apart.
class SectionHeader extends StatelessWidget {
  final String text;

  /// A count or short note set after [text] in the same style, e.g. "(12)".
  final Widget? trailing;

  /// Insets around the label. Defaults to the screen gutter at the sides and
  /// a wider gap above than below, so the header binds to the rows it names.
  final EdgeInsetsGeometry padding;

  const SectionHeader(
    this.text, {
    super.key,
    this.trailing,
    this.padding = const EdgeInsetsDirectional.fromSTEB(
      AppSpacing.xl,
      AppSpacing.lg,
      AppSpacing.xl,
      AppSpacing.xs,
    ),
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final style = theme.textTheme.titleSmall?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    return Semantics(
      header: true,
      child: Padding(
        padding: padding,
        child: Row(
          children: [
            Flexible(child: Text(text, style: style)),
            if (trailing != null) ...[
              const SizedBox(width: AppSpacing.sm),
              DefaultTextStyle.merge(style: style, child: trailing!),
            ],
          ],
        ),
      ),
    );
  }
}
