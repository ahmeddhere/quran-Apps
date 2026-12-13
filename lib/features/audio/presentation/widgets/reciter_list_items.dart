import 'package:flutter/material.dart';
import 'package:flutter_remix/flutter_remix.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_tokens.dart';
import '../../../../core/widgets/status_pill.dart';
import '../../../../l10n/l10n.dart';

// The pieces both reciter pickers are built from — the Qur'an reciter one
// (`ReciterPickerSheet`) and the Tafsiir Sheikh one — so the two read as one
// design: the active reciter on a card of its own, everyone else as plain
// monogram rows.

/// The active reciter, set apart at the top so it is never hunted for in the
/// list — and never hidden under the reader's floating volume control, as a
/// trailing check on a full-width row was.
class CurrentReciterCard extends StatelessWidget {
  const CurrentReciterCard({
    super.key,
    required this.name,
    required this.onTap,
  });

  final String name;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final colors = AppColors.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.sm,
        AppSpacing.lg,
        AppSpacing.xs,
      ),
      child: Semantics(
        selected: true,
        child: Material(
          color: scheme.surfaceContainerLowest,
          shape: RoundedRectangleBorder(
            borderRadius: AppRadius.medium,
            side: BorderSide(color: scheme.outlineVariant),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.md),
              child: Row(
                children: [
                  ReciterMonogram(
                    name,
                    background: colors.actionFill,
                    foreground: colors.onActionFill,
                  ),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.titleMedium,
                        ),
                        const SizedBox(height: 2),
                        Text(
                          context.l10n.audioCurrentReciter,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Icon(FlutterRemix.check_line, color: colors.accent),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// One reciter in a picker's list: monogram, name, a "New" tag when [isNew],
/// a "Saved" tag when [isSaved], and a check when [isSelected].
class ReciterRow extends StatelessWidget {
  const ReciterRow({
    super.key,
    required this.name,
    required this.onTap,
    this.isSelected = false,
    this.isSaved = false,
    this.isNew = false,
  });

  final String name;
  final bool isSelected;
  final bool isSaved;
  final bool isNew;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = AppColors.of(context);
    return Semantics(
      selected: isSelected,
      button: true,
      child: InkWell(
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 56),
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.xl,
              vertical: AppSpacing.sm,
            ),
            child: Row(
              children: [
                ReciterMonogram(
                  name,
                  background: colors.tint,
                  foreground: theme.colorScheme.primary,
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Text(
                    name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodyLarge,
                  ),
                ),
                if (isNew) ...[
                  const SizedBox(width: AppSpacing.sm),
                  StatusPill(
                    label: context.l10n.audioNewTag,
                    tone: StatusTone.accent,
                  ),
                ],
                if (isSaved) ...[
                  const SizedBox(width: AppSpacing.sm),
                  StatusPill(label: context.l10n.audioSavedTag),
                ],
                if (isSelected) ...[
                  const SizedBox(width: AppSpacing.sm),
                  Icon(FlutterRemix.check_line, color: colors.accent),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// A reciter's initials in a circle — up to two letters, see [initialsOf].
class ReciterMonogram extends StatelessWidget {
  const ReciterMonogram(
    this.name, {
    super.key,
    required this.background,
    required this.foreground,
  });

  final String name;
  final Color background;
  final Color foreground;

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: Container(
        width: AppSizes.badge,
        height: AppSizes.badge,
        alignment: Alignment.center,
        decoration: BoxDecoration(color: background, shape: BoxShape.circle),
        child: Text(
          initialsOf(name),
          style: Theme.of(context).textTheme.labelLarge?.copyWith(
            color: foreground,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }
}

/// Up to two letters for [name]'s monogram: its first word and its last,
/// without an Arabic article ("Az-Zahrani" gives Z, not A). A title the
/// tafsir Shuyuukh carry ("Sheekh") is passed over, so two of them never
/// share an "S".
String initialsOf(String name) {
  final words = [
    for (final word in name.trim().split(RegExp(r'\s+')))
      if (!_titles.contains(word.toLowerCase())) word,
  ];
  if (words.isEmpty) return '';
  final first = words.first;
  final last = words.length > 1
      ? words.last.replaceFirst(
          RegExp(r'^((al|as|az|ash|ad|ar|an|at|el)-|ال)', caseSensitive: false),
          '',
        )
      : '';
  return [
    if (first.isNotEmpty) first[0],
    if (last.isNotEmpty) last[0],
  ].join().toUpperCase();
}

const _titles = {
  'sheekh',
  'sheikh',
  'shaykh',
  'sh.',
  'dr.',
  'الشيخ',
  'الدكتور',
};
