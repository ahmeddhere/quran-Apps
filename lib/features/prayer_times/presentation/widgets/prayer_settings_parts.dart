import 'package:flutter/material.dart';
import 'package:flutter_remix/flutter_remix.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_tokens.dart';
import '../../../../core/widgets/section_header.dart';

// The small pieces prayer settings and its pickers are built from: one card
// per group of rows, a few row kinds, and their selection marks.

/// A group's name, set just inside the card's edge.
class SettingsHeader extends StatelessWidget {
  final String text;
  final bool first;

  const SettingsHeader(this.text, {super.key, this.first = false});

  @override
  Widget build(BuildContext context) => SectionHeader(
    text,
    padding: EdgeInsetsDirectional.fromSTEB(
      AppSpacing.xs,
      first ? 0 : AppSpacing.xl,
      AppSpacing.xs,
      AppSpacing.sm,
    ),
  );
}

/// One card holding a group's rows, a hairline between each. Rows grow and
/// shrink in place when one appears or goes.
class SettingsGroup extends StatelessWidget {
  final List<Widget> children;

  /// Where the hairlines start — past the icon column when rows have icons.
  final double dividerIndent;

  const SettingsGroup({
    super.key,
    required this.children,
    this.dividerIndent = AppSpacing.lg,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Material(
      color: theme.cardTheme.color ?? scheme.surface,
      shape: RoundedRectangleBorder(
        borderRadius: AppRadius.large,
        side: BorderSide(color: scheme.outlineVariant),
      ),
      clipBehavior: Clip.antiAlias,
      child: AnimatedSize(
        duration: AppMotion.duration(context, AppMotion.standard),
        curve: AppMotion.enter,
        alignment: AlignmentDirectional.topCenter,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (var i = 0; i < children.length; i++) ...[
              if (i > 0)
                Divider(
                  height: 1,
                  thickness: 1,
                  indent: dividerIndent,
                  endIndent: AppSpacing.lg,
                  color: scheme.outlineVariant,
                ),
              children[i],
            ],
          ],
        ),
      ),
    );
  }
}

/// The rounded square behind a row's icon — washed in the accent while its
/// preference is on.
class SettingsIconTile extends StatelessWidget {
  final IconData icon;
  final bool active;

  const SettingsIconTile({super.key, required this.icon, this.active = true});

  static const double size = 36;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final colors = AppColors.of(context);
    return AnimatedContainer(
      duration: AppMotion.duration(context, AppMotion.fast),
      curve: Curves.easeOut,
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: active ? colors.tint : scheme.surfaceContainerHighest,
        borderRadius: AppRadius.medium,
      ),
      child: Icon(
        icon,
        size: AppIconSize.small,
        color: active ? colors.accent : scheme.onSurfaceVariant,
      ),
    );
  }
}

/// Where a row's text starts — the hairline indent for icon rows.
const double settingsTextIndent =
    AppSpacing.lg + SettingsIconTile.size + AppSpacing.md;

/// A setting that opens its own picker: icon, the setting's name, the value
/// now chosen under it, and a chevron pointing the way the page will slide.
class SettingsNavRow extends StatelessWidget {
  final IconData icon;
  final String title;
  final String value;
  final VoidCallback onTap;

  const SettingsNavRow({
    super.key,
    required this.icon,
    required this.title,
    required this.value,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final colors = AppColors.of(context);
    final rtl = Directionality.of(context) == TextDirection.rtl;

    return Semantics(
      button: true,
      child: InkWell(
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 64),
          child: Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(
              AppSpacing.lg,
              AppSpacing.md,
              AppSpacing.md,
              AppSpacing.md,
            ),
            child: Row(
              children: [
                SettingsIconTile(icon: icon),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        value,
                        style: theme.textTheme.bodyLarge?.copyWith(
                          color: scheme.onSurface,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Icon(
                  rtl
                      ? FlutterRemix.arrow_left_s_line
                      : FlutterRemix.arrow_right_s_line,
                  size: AppIconSize.listInline,
                  color: colors.accent,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// A setting that opens a list in place, under itself: icon, the setting
/// name, the value now chosen, and a chevron that turns over as it opens.
class SettingsExpandRow extends StatelessWidget {
  final IconData icon;
  final String title;
  final String value;
  final bool expanded;
  final VoidCallback onTap;

  const SettingsExpandRow({
    super.key,
    required this.icon,
    required this.title,
    required this.value,
    required this.expanded,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final colors = AppColors.of(context);

    return Semantics(
      button: true,
      expanded: expanded,
      child: InkWell(
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 64),
          child: Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(
              AppSpacing.lg,
              AppSpacing.md,
              AppSpacing.md,
              AppSpacing.md,
            ),
            child: Row(
              children: [
                SettingsIconTile(icon: icon),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        value,
                        style: theme.textTheme.bodyLarge?.copyWith(
                          color: scheme.onSurface,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                AnimatedRotation(
                  turns: expanded ? 0.5 : 0,
                  duration: AppMotion.duration(context, AppMotion.standard),
                  curve: AppMotion.enter,
                  child: Icon(
                    FlutterRemix.arrow_down_s_line,
                    size: AppIconSize.listInline,
                    color: colors.accent,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// A preference row: icon, title, a line of explanation and its switch. The
/// whole row toggles, not only the switch.
class SettingsSwitchRow extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;

  const SettingsSwitchRow({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.value,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return MergeSemantics(
      child: InkWell(
        onTap: () => onChanged(!value),
        child: Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(
            AppSpacing.lg,
            AppSpacing.md,
            AppSpacing.md,
            AppSpacing.md,
          ),
          child: Row(
            children: [
              SettingsIconTile(icon: icon, active: value),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: theme.textTheme.bodyLarge?.copyWith(
                        color: scheme.onSurface,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Switch(value: value, onChanged: onChanged),
            ],
          ),
        ),
      ),
    );
  }
}

/// One choice of a list: a radio mark, its name, an optional hint and an
/// optional badge (e.g. "Suggested for your area").
class SettingsChoiceRow extends StatelessWidget {
  final String title;
  final String? subtitle;
  final String? badge;
  final bool selected;
  final VoidCallback onTap;

  const SettingsChoiceRow({
    super.key,
    required this.title,
    required this.selected,
    required this.onTap,
    this.subtitle,
    this.badge,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final colors = AppColors.of(context);
    return Semantics(
      button: true,
      selected: selected,
      inMutuallyExclusiveGroup: true,
      child: InkWell(
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: AppSizes.minTapTarget),
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.lg,
              vertical: AppSpacing.md,
            ),
            child: Row(
              children: [
                SettingsRadioMark(selected: selected),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: theme.textTheme.bodyLarge?.copyWith(
                          color: scheme.onSurface,
                          fontWeight: selected
                              ? FontWeight.w700
                              : FontWeight.w500,
                        ),
                      ),
                      if (subtitle != null) ...[
                        const SizedBox(height: 2),
                        Text(
                          subtitle!,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                      if (badge != null) ...[
                        const SizedBox(height: AppSpacing.xs),
                        DecoratedBox(
                          decoration: BoxDecoration(
                            color: colors.tint,
                            borderRadius: AppRadius.pill,
                          ),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: AppSpacing.sm,
                              vertical: 2,
                            ),
                            child: Text(
                              badge!,
                              style: theme.textTheme.labelSmall?.copyWith(
                                color: colors.accent,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// A ring that fills with a dot when chosen; the dot grows in rather than
/// popping.
class SettingsRadioMark extends StatelessWidget {
  final bool selected;

  const SettingsRadioMark({super.key, required this.selected});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final colors = AppColors.of(context);
    final duration = AppMotion.duration(context, AppMotion.fast);
    return AnimatedContainer(
      duration: duration,
      curve: Curves.easeOut,
      width: 22,
      height: 22,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(
          color: selected ? colors.accent : scheme.outline,
          width: 2,
        ),
      ),
      alignment: Alignment.center,
      child: AnimatedScale(
        scale: selected ? 1 : 0.5,
        duration: duration,
        curve: AppMotion.enter,
        child: AnimatedOpacity(
          opacity: selected ? 1 : 0,
          duration: duration,
          child: Container(
            width: 10,
            height: 10,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: colors.accent,
            ),
          ),
        ),
      ),
    );
  }
}

typedef SettingsSegment<T> = ({T value, IconData icon, String label});

/// Two or three options side by side on one track; the chosen one rides on
/// a raised thumb that slides to the tap.
class SettingsSegmented<T> extends StatelessWidget {
  final T value;
  final List<SettingsSegment<T>> options;
  final ValueChanged<T> onChanged;

  const SettingsSegmented({
    super.key,
    required this.value,
    required this.options,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final colors = AppColors.of(context);
    final index = options.indexWhere((o) => o.value == value);
    final rtl = Directionality.of(context) == TextDirection.rtl;
    final n = options.length;
    // -1 … 1 across the track, mirrored for right-to-left.
    final x = n == 1 ? 0.0 : (index / (n - 1)) * 2 - 1;

    return Container(
      height: 48,
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest,
        borderRadius: AppRadius.medium,
      ),
      child: Stack(
        children: [
          AnimatedAlign(
            alignment: Alignment(rtl ? -x : x, 0),
            duration: AppMotion.duration(context, AppMotion.standard),
            curve: AppMotion.enter,
            child: FractionallySizedBox(
              widthFactor: 1 / n,
              heightFactor: 1,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: colors.actionFill,
                  borderRadius: BorderRadius.circular(AppRadius.md - 4),
                ),
              ),
            ),
          ),
          Positioned.fill(
            child: Row(
              children: [
                for (final o in options)
                  Expanded(
                    child: Semantics(
                      button: true,
                      selected: o.value == value,
                      inMutuallyExclusiveGroup: true,
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () => onChanged(o.value),
                        child: _SegmentLabel(
                          icon: o.icon,
                          label: o.label,
                          selected: o.value == value,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SegmentLabel extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool selected;

  const _SegmentLabel({
    required this.icon,
    required this.label,
    required this.selected,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = AppColors.of(context);
    final color = selected
        ? colors.onActionFill
        : theme.colorScheme.onSurfaceVariant;
    return TweenAnimationBuilder<Color?>(
      tween: ColorTween(end: color),
      duration: AppMotion.duration(context, AppMotion.fast),
      builder: (context, c, _) => Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, size: AppIconSize.small, color: c),
          const SizedBox(width: AppSpacing.sm),
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.labelLarge?.copyWith(
                color: c,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// The one action of a settings page, pinned under its list: a hairline
/// marks where the list scrolls under it.
class SettingsBottomAction extends StatelessWidget {
  final String label;
  final VoidCallback onPressed;

  const SettingsBottomAction({
    super.key,
    required this.label,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return DecoratedBox(
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: scheme.outlineVariant)),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.lg,
          AppSpacing.md,
          AppSpacing.lg,
          AppSpacing.md,
        ),
        child: FilledButton(
          style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
          onPressed: onPressed,
          child: Text(label),
        ),
      ),
    );
  }
}
