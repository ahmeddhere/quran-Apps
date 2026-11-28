import 'package:flutter/material.dart';
import 'package:flutter_remix/flutter_remix.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_tokens.dart';
import '../../../../core/widgets/section_header.dart';

// The few controls prayer settings is built from: a section card of rows,
// a plain row that opens a choice sheet, a switch row, and a strip of
// buttons for a choice small enough to show all at once. Every sheet is
// the same [showPrayerSelect], so there is one way to pick from a list.

/// Horizontal inset of every row's content inside a section card.
const double _rowInset = AppSpacing.lg;

/// A titled card of rows with a hairline between each.
class PrayerFormSection extends StatelessWidget {
  final String title;
  final List<Widget> children;
  final bool first;

  const PrayerFormSection({
    super.key,
    required this.title,
    required this.children,
    this.first = false,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionHeader(
          title,
          padding: EdgeInsetsDirectional.fromSTEB(
            AppSpacing.xs,
            first ? 0 : AppSpacing.xxl,
            AppSpacing.xs,
            AppSpacing.sm,
          ),
        ),
        Material(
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
                      indent: _rowInset,
                      endIndent: _rowInset,
                      color: scheme.outlineVariant,
                    ),
                  children[i],
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }
}

TextStyle? _labelStyle(ThemeData theme) => theme.textTheme.bodyLarge?.copyWith(
  color: theme.colorScheme.onSurface,
  fontWeight: FontWeight.w600,
);

TextStyle? _mutedStyle(ThemeData theme) => theme.textTheme.bodySmall?.copyWith(
  color: theme.colorScheme.onSurfaceVariant,
  height: 1.4,
);

/// A setting that opens a choice sheet: its name, the value chosen on the
/// far side, and a chevron pointing the way it opens.
class PrayerNavRow extends StatelessWidget {
  final String label;
  final String value;
  final VoidCallback onTap;

  const PrayerNavRow({
    super.key,
    required this.label,
    required this.value,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final rtl = Directionality.of(context) == TextDirection.rtl;
    return Semantics(
      button: true,
      child: InkWell(
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 56),
          child: Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(
              _rowInset,
              AppSpacing.md,
              AppSpacing.md,
              AppSpacing.md,
            ),
            child: Row(
              children: [
                // Both sides wrap on a narrow phone rather than overflow.
                Flexible(child: Text(label, style: _labelStyle(theme))),
                const SizedBox(width: AppSpacing.lg),
                Expanded(
                  child: Text(
                    value,
                    textAlign: TextAlign.end,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ),
                const SizedBox(width: AppSpacing.xs),
                Icon(
                  rtl
                      ? FlutterRemix.arrow_left_s_line
                      : FlutterRemix.arrow_right_s_line,
                  size: AppIconSize.listInline,
                  color: scheme.onSurfaceVariant,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// A switch row: name and one line of explanation, the switch on the far
/// side. The whole row toggles.
class PrayerSwitchField extends StatelessWidget {
  final String label;
  final String description;
  final bool value;
  final ValueChanged<bool> onChanged;

  const PrayerSwitchField({
    super.key,
    required this.label,
    required this.description,
    required this.value,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return MergeSemantics(
      child: InkWell(
        onTap: () => onChanged(!value),
        child: Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(
            _rowInset,
            AppSpacing.md,
            AppSpacing.md,
            AppSpacing.md,
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(label, style: _labelStyle(theme)),
                    const SizedBox(height: 2),
                    Text(description, style: _mutedStyle(theme)),
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              Switch(value: value, onChanged: onChanged),
            ],
          ),
        ),
      ),
    );
  }
}

/// A short note in a section, beside an icon.
class PrayerFormNote extends StatelessWidget {
  final IconData icon;
  final String text;

  const PrayerFormNote({super.key, required this.icon, required this.text});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        _rowInset,
        AppSpacing.md,
        _rowInset,
        AppSpacing.md,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 1),
            child: Icon(
              icon,
              size: AppIconSize.small,
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(child: Text(text, style: _mutedStyle(theme))),
        ],
      ),
    );
  }
}

/// One button of a [PrayerSegmented] strip.
typedef PrayerSegment<T> = ({T value, IconData icon, String label});

/// A labelled row with a strip of buttons under its name, one lit: the
/// lit one rides on a thumb that slides to the tap.
class PrayerSegmented<T> extends StatelessWidget {
  final String label;
  final T value;
  final List<PrayerSegment<T>> segments;
  final ValueChanged<T> onChanged;

  const PrayerSegmented({
    super.key,
    required this.label,
    required this.value,
    required this.segments,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final colors = AppColors.of(context);
    final rtl = Directionality.of(context) == TextDirection.rtl;
    final n = segments.length;
    final index = segments.indexWhere((s) => s.value == value);
    // -1 … 1 across the track, mirrored for right-to-left.
    final x = n == 1 ? 0.0 : (index / (n - 1)) * 2 - 1;
    final duration = AppMotion.duration(context, AppMotion.standard);

    return Padding(
      padding: const EdgeInsets.fromLTRB(
        _rowInset,
        AppSpacing.md,
        _rowInset,
        AppSpacing.md,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(label, style: _labelStyle(theme)),
          const SizedBox(height: AppSpacing.sm),
          Container(
            height: 60,
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              color: scheme.surfaceContainerHighest,
              borderRadius: AppRadius.medium,
            ),
            child: Stack(
              children: [
                AnimatedAlign(
                  alignment: Alignment(rtl ? -x : x, 0),
                  duration: duration,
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
                      for (final s in segments)
                        Expanded(
                          child: _Segment(
                            segment: s,
                            selected: s.value == value,
                            onTap: () => onChanged(s.value),
                          ),
                        ),
                    ],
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

class _Segment<T> extends StatelessWidget {
  final PrayerSegment<T> segment;
  final bool selected;
  final VoidCallback onTap;

  const _Segment({
    required this.segment,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = AppColors.of(context);
    final color = selected
        ? colors.onActionFill
        : theme.colorScheme.onSurfaceVariant;
    final duration = AppMotion.duration(context, AppMotion.fast);
    return Semantics(
      button: true,
      selected: selected,
      inMutuallyExclusiveGroup: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            TweenAnimationBuilder<Color?>(
              tween: ColorTween(end: color),
              duration: duration,
              builder: (_, c, _) =>
                  Icon(segment.icon, size: AppIconSize.small, color: c),
            ),
            const SizedBox(height: 2),
            AnimatedDefaultTextStyle(
              duration: duration,
              style: (theme.textTheme.labelSmall ?? const TextStyle()).copyWith(
                color: color,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
              ),
              child: Text(
                segment.label,
                maxLines: 1,
                overflow: TextOverflow.fade,
                softWrap: false,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// One choice in a choice sheet.
typedef PrayerSelectOption<T> = ({T value, String title, String? description});

/// Choices shown together under an optional small label.
typedef PrayerSelectGroup<T> = ({
  String? label,
  List<PrayerSelectOption<T>> options,
});

/// The one sheet every list choice opens: its title, then the choices —
/// grouped when [groups] give labels — the chosen one washed and checked.
/// A tap chooses and closes. [trailing] adds a control beside a choice (the
/// voice's play button) that does not choose.
Future<T?> showPrayerSelect<T>({
  required BuildContext context,
  required String title,
  required List<PrayerSelectGroup<T>> groups,
  required T selected,
  Widget Function(T value)? trailing,
}) => showModalBottomSheet<T>(
  context: context,
  showDragHandle: true,
  isScrollControlled: true,
  useSafeArea: true,
  builder: (sheetContext) {
    final theme = Theme.of(sheetContext);
    final maxHeight = MediaQuery.sizeOf(sheetContext).height * 0.8;
    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: maxHeight),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(
              AppSpacing.xxl,
              0,
              AppSpacing.xxl,
              AppSpacing.sm,
            ),
            child: Text(
              title,
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          Flexible(
            child: ListView(
              shrinkWrap: true,
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.sm,
                0,
                AppSpacing.sm,
                AppSpacing.lg,
              ),
              children: [
                for (final g in groups) ...[
                  if (g.label case final label?)
                    Padding(
                      padding: const EdgeInsetsDirectional.fromSTEB(
                        AppSpacing.lg,
                        AppSpacing.md,
                        AppSpacing.lg,
                        AppSpacing.xs,
                      ),
                      child: Text(
                        label,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    )
                  else if (g != groups.first)
                    const SizedBox(height: AppSpacing.sm),
                  for (final o in g.options)
                    _SelectItem<T>(
                      option: o,
                      selected: o.value == selected,
                      trailing: trailing?.call(o.value),
                      onTap: () => Navigator.of(sheetContext).pop(o.value),
                    ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  },
);

class _SelectItem<T> extends StatelessWidget {
  final PrayerSelectOption<T> option;
  final bool selected;
  final Widget? trailing;
  final VoidCallback onTap;

  const _SelectItem({
    required this.option,
    required this.selected,
    required this.onTap,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final colors = AppColors.of(context);
    final description = option.description;
    return Semantics(
      selected: selected,
      inMutuallyExclusiveGroup: true,
      button: true,
      child: Material(
        color: selected ? colors.tint : Colors.transparent,
        borderRadius: AppRadius.medium,
        child: InkWell(
          onTap: onTap,
          borderRadius: AppRadius.medium,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 52),
            child: Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(
                AppSpacing.lg,
                AppSpacing.sm,
                AppSpacing.md,
                AppSpacing.sm,
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          option.title,
                          style: theme.textTheme.bodyLarge?.copyWith(
                            color: scheme.onSurface,
                            fontWeight: selected
                                ? FontWeight.w700
                                : FontWeight.w500,
                          ),
                        ),
                        if (description != null && description.isNotEmpty)
                          Padding(
                            padding: const EdgeInsets.only(top: 2),
                            child: Text(description, style: _mutedStyle(theme)),
                          ),
                      ],
                    ),
                  ),
                  if (trailing case final t?) ...[
                    const SizedBox(width: AppSpacing.sm),
                    t,
                  ],
                  const SizedBox(width: AppSpacing.sm),
                  SizedBox(
                    width: AppIconSize.listInline,
                    child: selected
                        ? Icon(
                            FlutterRemix.check_line,
                            size: AppIconSize.listInline,
                            color: colors.accent,
                          )
                        : null,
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
