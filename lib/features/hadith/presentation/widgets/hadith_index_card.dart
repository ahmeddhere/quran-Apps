import 'package:flutter/material.dart';

import '../../../../core/theme/app_tokens.dart';
import '../../../../l10n/l10n.dart';
import '../hadith_reader_colors.dart';

/// One rounded, filled card of a Hadith index — the Fahras's Kitab rows,
/// a Kitab's Baab rows and a Baab's hadith rows all share this shape, so
/// the three levels read as one hierarchy.
///
/// [title] is the row's own heading ("كتاب 1: …", "باب 3: …", "حديث رقم
/// 12"); [subtitle], when given, sits under it in a lighter weight — a
/// hadith's opening words, or a heading-only Baab's note. A null [onTap]
/// renders the card muted: there is nowhere to go.
///
/// Either line may be Arabic content or a localized label ("Before the
/// first chapter", a heading-only Baab's note), so each takes the
/// direction of its own text — see [contentDirectionOf].
class HadithIndexCard extends StatelessWidget {
  final String title;
  final String? subtitle;
  final int subtitleMaxLines;
  final bool isActive;
  final VoidCallback? onTap;

  const HadithIndexCard({
    super.key,
    required this.title,
    required this.onTap,
    this.subtitle,
    this.subtitleMaxLines = 2,
    this.isActive = false,
  });

  @override
  Widget build(BuildContext context) {
    final colors = HadithReaderColors.of(context);
    final textTheme = Theme.of(context).textTheme;
    final enabled = onTap != null;
    final ink = isActive
        ? colors.onButtonFill
        : enabled
        ? colors.onChipFill
        : colors.onSurfaceMuted;
    final muted = isActive ? ink : colors.onSurfaceMuted;

    return Material(
      color: isActive ? colors.accent : colors.chipFill,
      borderRadius: AppRadius.large,
      child: InkWell(
        onTap: onTap,
        borderRadius: AppRadius.large,
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.lg,
            vertical: AppSpacing.lg,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                title,
                textDirection: contentDirectionOf(title),
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: textTheme.titleMedium?.copyWith(
                  color: ink,
                  fontSize: 18,
                  fontWeight: FontWeight.w600,
                ),
              ),
              if (subtitle case final text?) ...[
                const SizedBox(height: AppSpacing.xs),
                Text(
                  text,
                  textDirection: contentDirectionOf(text),
                  textAlign: TextAlign.center,
                  maxLines: subtitleMaxLines,
                  overflow: TextOverflow.ellipsis,
                  style: textTheme.bodyLarge?.copyWith(
                    color: muted,
                    fontSize: 17,
                    height: 1.6,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
