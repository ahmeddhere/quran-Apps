import 'package:flutter/material.dart';

import '../theme/app_tokens.dart';

/// Generic centered empty-state placeholder (e.g. no bookmarks yet), and the
/// base of [ErrorView].
class EmptyState extends StatelessWidget {
  final IconData icon;
  final String title;
  final String? subtitle;

  /// A single way forward — "Retry", "Download" — set under the text.
  final Widget? action;

  /// Ink of the glyph and of its washed disc. Defaults to the muted ink;
  /// [ErrorView] passes the scheme's error colour.
  final Color? iconColor;

  const EmptyState({
    super.key,
    required this.icon,
    required this.title,
    this.subtitle,
    this.action,
    this.iconColor,
  });

  /// Keeps the subtitle inside a comfortable measure on a wide screen instead
  /// of running it across the full width as one long line.
  static const double _maxWidth = 280;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final glyph = iconColor ?? scheme.onSurfaceVariant;

    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(AppSpacing.xxl),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: _maxWidth),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // A washed disc behind the glyph: a bare 56px outline icon reads
              // as a broken image, a contained one reads as a placeholder.
              DecoratedBox(
                decoration: BoxDecoration(
                  color: (iconColor ?? scheme.onSurface).withValues(
                    alpha: iconColor == null
                        ? AppOpacity.subtleFill
                        : AppOpacity.accentWash(context),
                  ),
                  shape: BoxShape.circle,
                ),
                child: Padding(
                  padding: const EdgeInsets.all(AppSpacing.lg),
                  child: Icon(icon, size: AppSpacing.xxxl, color: glyph),
                ),
              ),
              const SizedBox(height: AppSpacing.lg),
              Text(
                title,
                style: theme.textTheme.titleMedium?.copyWith(
                  color: scheme.onSurface,
                ),
                textAlign: TextAlign.center,
              ),
              if (subtitle != null) ...[
                const SizedBox(height: AppSpacing.sm),
                Text(
                  subtitle!,
                  // onSurfaceVariant rather than outline: outline is a border
                  // colour and falls below 4.5:1 as body text.
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                  textAlign: TextAlign.center,
                ),
              ],
              if (action != null) ...[
                const SizedBox(height: AppSpacing.xl),
                action!,
              ],
            ],
          ),
        ),
      ),
    );
  }
}
