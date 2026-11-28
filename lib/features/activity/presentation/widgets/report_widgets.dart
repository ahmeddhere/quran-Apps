import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_remix/flutter_remix.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_tokens.dart';
import '../../../../core/theme/directional_icons.dart';
import '../../../../l10n/l10n.dart';
import '../../../hijri_calendar/presentation/hijri_labels.dart';
import '../../../tasbih/domain/tasbih_period.dart';
import '../../../tasbih/presentation/widgets/tasbih_labels.dart';
import '../../domain/activity_report.dart';

/// Tabular figures, so a column of counts doesn't jitter as it changes.
const List<FontFeature> _tabular = [FontFeature.tabularFigures()];

String fmtCount(BuildContext context, int n) => tasbihFmt(context, n);

/// One decimal place where it says something ("2.5"), none where it
/// wouldn't ("12").
String fmtDecimal(BuildContext context, double n) {
  final rounded = (n * 10).round() / 10;
  if (n >= 10 || rounded == rounded.roundToDouble()) {
    return fmtCount(context, n.round());
  }
  return rounded.toStringAsFixed(1);
}

String fmtPercent(BuildContext context, double fraction) =>
    '${fmtCount(context, (fraction * 100).round())}%';

/// "November 21, 2026" in the interface language.
String fmtDate(BuildContext context, DateTime d) =>
    context.l10n.gregorianDate(d);

/// "Tue 18".
String fmtShortDay(BuildContext context, DateTime d) =>
    '${context.l10n.weekdayShortName(d.weekday - 1)} ${fmtCount(context, d.day)}';

/// A section of a report: a heading and its content on one raised card.
class ReportCard extends StatelessWidget {
  final String? title;
  final Widget? trailing;
  final Widget child;
  final EdgeInsetsGeometry padding;

  const ReportCard({
    super.key,
    this.title,
    this.trailing,
    required this.child,
    this.padding = const EdgeInsets.all(AppSpacing.lg),
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Card(
      margin: const EdgeInsets.only(bottom: AppSpacing.md),
      shape: RoundedRectangleBorder(
        borderRadius: AppRadius.large,
        side: BorderSide(color: scheme.outlineVariant),
      ),
      child: Padding(
        padding: padding,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (title != null) ...[
              Row(
                children: [
                  Expanded(
                    child: Semantics(
                      header: true,
                      child: Text(title!, style: theme.textTheme.titleSmall),
                    ),
                  ),
                  ?trailing,
                ],
              ),
              const SizedBox(height: AppSpacing.md),
            ],
            child,
          ],
        ),
      ),
    );
  }
}

/// The period switch (Day / Week / Month) and the stepper through periods.
class PeriodBar extends StatelessWidget {
  final ReportPeriod period;
  final DateTime anchor;
  final DateTime today;
  final ValueChanged<ReportPeriod> onPeriod;
  final ValueChanged<DateTime> onAnchor;

  const PeriodBar({
    super.key,
    required this.period,
    required this.anchor,
    required this.today,
    required this.onPeriod,
    required this.onAnchor,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final days = daysOf(period, anchor);
    final containsToday = days.contains(today);
    final next = shiftPeriod(period, anchor, 1);
    final canNext = !daysOf(period, next).first.isAfter(today);

    final first = days.first;
    final last = days.last;
    final String headline;
    final String detail;
    switch (period) {
      case ReportPeriod.day:
        headline = containsToday
            ? l10n.activityToday
            : l10n.weekdayName(first.weekday - 1);
        detail = fmtDate(context, first);
      case ReportPeriod.week:
        headline = containsToday
            ? l10n.activityThisWeek
            : '${fmtShortDay(context, first)} – ${fmtShortDay(context, last)}';
        detail = '${fmtDate(context, first)} – ${fmtDate(context, last)}';
      case ReportPeriod.month:
        headline = containsToday
            ? l10n.activityThisMonth
            : l10n.gregorianMonthName(first.month);
        detail =
            '${l10n.gregorianMonthName(first.month)} ${first.year}';
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SegmentedButton<ReportPeriod>(
          showSelectedIcon: false,
          segments: [
            ButtonSegment(
              value: ReportPeriod.day,
              label: Text(l10n.activityPeriodDay),
            ),
            ButtonSegment(
              value: ReportPeriod.week,
              label: Text(l10n.activityPeriodWeek),
            ),
            ButtonSegment(
              value: ReportPeriod.month,
              label: Text(l10n.activityPeriodMonth),
            ),
          ],
          selected: {period},
          onSelectionChanged: (s) {
            HapticFeedback.selectionClick();
            onPeriod(s.first);
          },
        ),
        const SizedBox(height: AppSpacing.sm),
        Row(
          children: [
            IconButton(
              tooltip: l10n.activityPrevious,
              icon: const Icon(DirectionalIcons.backChevron),
              onPressed: () => onAnchor(shiftPeriod(period, anchor, -1)),
            ),
            Expanded(
              child: InkWell(
                borderRadius: AppRadius.medium,
                // Back to the period holding today.
                onTap: containsToday ? null : () => onAnchor(today),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
                  child: Column(
                    children: [
                      Text(
                        headline,
                        textAlign: TextAlign.center,
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Text(
                        detail,
                        textAlign: TextAlign.center,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            IconButton(
              tooltip: l10n.activityNext,
              icon: const Icon(DirectionalIcons.forwardChevron),
              onPressed: canNext
                  ? () => onAnchor(
                      daysOf(period, next).contains(today) ? today : next,
                    )
                  : null,
            ),
          ],
        ),
      ],
    );
  }
}

/// One figure and what it counts.
class StatTile extends StatelessWidget {
  final String label;
  final String value;
  final String? caption;

  const StatTile({
    super.key,
    required this.label,
    required this.value,
    this.caption,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    return Semantics(
      container: true,
      label: '$label: $value${caption == null ? '' : ', $caption'}',
      excludeSemantics: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.labelMedium?.copyWith(color: muted),
          ),
          const SizedBox(height: AppSpacing.xs),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: AlignmentDirectional.centerStart,
            child: Text(
              value,
              style: theme.textTheme.headlineSmall?.copyWith(
                fontWeight: FontWeight.w700,
                fontFeatures: _tabular,
              ),
            ),
          ),
          if (caption != null)
            Text(
              caption!,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.bodySmall?.copyWith(color: muted),
            ),
        ],
      ),
    );
  }
}

/// [StatTile]s two to a row.
class StatGrid extends StatelessWidget {
  final List<StatTile> tiles;

  const StatGrid({super.key, required this.tiles});

  @override
  Widget build(BuildContext context) {
    final rows = <Widget>[];
    for (var i = 0; i < tiles.length; i += 2) {
      if (i > 0) rows.add(const SizedBox(height: AppSpacing.lg));
      rows.add(
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(child: tiles[i]),
            const SizedBox(width: AppSpacing.lg),
            Expanded(
              child: i + 1 < tiles.length
                  ? tiles[i + 1]
                  : const SizedBox.shrink(),
            ),
          ],
        ),
      );
    }
    return Column(children: rows);
  }
}

/// The streak block: the current run, on the app's filled navy, with the best
/// run under it. The one filled block on a report, so it reads first.
class StreakBanner extends StatelessWidget {
  final int current;
  final int best;
  final String? footer;

  const StreakBanner({
    super.key,
    required this.current,
    required this.best,
    this.footer,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final colors = AppColors.of(context);
    final ink = colors.onActionFill;
    return Semantics(
      container: true,
      label:
          '${l10n.activityCurrentStreak}: ${l10n.activityDays(current)}. '
          '${l10n.activityBestStreak}: ${l10n.activityDays(best)}',
      excludeSemantics: true,
      child: Container(
        margin: const EdgeInsets.only(bottom: AppSpacing.md),
        padding: const EdgeInsets.all(AppSpacing.lg),
        decoration: BoxDecoration(
          color: colors.actionFill,
          borderRadius: AppRadius.large,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Icon(FlutterRemix.fire_fill, color: ink, size: 28),
                const SizedBox(width: AppSpacing.sm),
                Text(
                  fmtCount(context, current),
                  style: theme.textTheme.displaySmall?.copyWith(
                    color: ink,
                    fontWeight: FontWeight.w800,
                    height: 1,
                    fontFeatures: _tabular,
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: 2),
                    child: Text(
                      l10n.activityCurrentStreak,
                      style: theme.textTheme.titleSmall?.copyWith(color: ink),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(
              '${l10n.activityBestStreak}: ${l10n.activityDays(best)}',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: ink.withValues(alpha: 0.85),
              ),
            ),
            if (footer != null) ...[
              const SizedBox(height: AppSpacing.xs),
              Text(
                footer!,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: ink.withValues(alpha: 0.85),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// A day-by-day bar chart. Tapping a bar shows that day's figure above the
/// chart; otherwise the span's total is shown.
class ActivityBarChart extends StatefulWidget {
  final List<DateTime> days;
  final int Function(DateTime) value;
  final DateTime today;

  /// What the figure counts, e.g. "Pages".
  final String unit;

  const ActivityBarChart({
    super.key,
    required this.days,
    required this.value,
    required this.today,
    required this.unit,
  });

  @override
  State<ActivityBarChart> createState() => _ActivityBarChartState();
}

class _ActivityBarChartState extends State<ActivityBarChart> {
  int? _selected;

  @override
  void didUpdateWidget(ActivityBarChart old) {
    super.didUpdateWidget(old);
    if (old.days.first != widget.days.first ||
        old.days.length != widget.days.length) {
      _selected = null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final colors = AppColors.of(context);
    final rtl = Directionality.of(context) == TextDirection.rtl;
    final values = [for (final d in widget.days) widget.value(d)];
    final total = values.fold(0, (a, b) => a + b);
    final max = values.fold(0, math.max);
    final sel = _selected;
    final headline = fmtCount(context, sel == null ? total : values[sel]);
    final sub = sel == null
        ? widget.unit
        : '${widget.unit}, ${fmtShortDay(context, widget.days[sel])}';
    final compact = widget.days.length > 10;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          headline,
          style: theme.textTheme.headlineSmall?.copyWith(
            fontWeight: FontWeight.w700,
            fontFeatures: _tabular,
          ),
        ),
        Text(
          sub,
          style: theme.textTheme.bodySmall?.copyWith(
            color: scheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        Semantics(
          label: [
            for (var i = 0; i < values.length; i++)
              if (values[i] > 0)
                '${fmtShortDay(context, widget.days[i])}: ${values[i]}',
          ].join(', '),
          child: SizedBox(
            height: 132,
            child: LayoutBuilder(
              builder: (context, constraints) {
                final n = widget.days.length;
                final slot = constraints.maxWidth / n;
                return GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTapDown: (details) {
                    var i = (details.localPosition.dx / slot).floor();
                    if (rtl) i = n - 1 - i;
                    i = i.clamp(0, n - 1);
                    HapticFeedback.selectionClick();
                    setState(() => _selected = _selected == i ? null : i);
                  },
                  child: TweenAnimationBuilder<double>(
                    // Keyed by span, so a new period grows in once; taps
                    // inside one don't replay it.
                    key: ValueKey('${widget.days.first}-$n-${widget.unit}'),
                    tween: Tween(begin: 0, end: 1),
                    duration: AppMotion.duration(context, AppMotion.slow),
                    curve: AppMotion.enter,
                    builder: (context, t, _) => CustomPaint(
                      size: Size.infinite,
                      painter: _BarsPainter(
                        values: values,
                        max: max,
                        growth: t,
                        selected: sel,
                        fill: colors.actionFill,
                        track: scheme.outlineVariant.withValues(alpha: 0.45),
                        highlight: colors.accent,
                        rtl: rtl,
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.xs),
        Row(
          children: [
            for (final d in widget.days)
              Expanded(
                child: Text(
                  compact
                      ? (d.day == 1 || d.day % 5 == 0
                            ? fmtCount(context, d.day)
                            : '')
                      : context.l10n.weekdayShortName(d.weekday - 1),
                  textAlign: TextAlign.center,
                  maxLines: 1,
                  softWrap: false,
                  overflow: TextOverflow.visible,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: d == widget.today
                        ? scheme.onSurface
                        : scheme.onSurfaceVariant,
                    fontWeight: d == widget.today ? FontWeight.w700 : null,
                  ),
                ),
              ),
          ],
        ),
      ],
    );
  }
}

class _BarsPainter extends CustomPainter {
  final List<int> values;
  final int max;
  final double growth;
  final int? selected;
  final Color fill;
  final Color track;
  final Color highlight;
  final bool rtl;

  _BarsPainter({
    required this.values,
    required this.max,
    required this.growth,
    required this.selected,
    required this.fill,
    required this.track,
    required this.highlight,
    required this.rtl,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final n = values.length;
    final slot = size.width / n;
    final barWidth = math.min(slot * 0.62, 28.0);
    final radius = Radius.circular(math.min(barWidth / 2, 6));
    for (var i = 0; i < n; i++) {
      final cx = slot * (rtl ? n - 1 - i : i) + slot / 2;
      final left = cx - barWidth / 2;
      canvas.drawRRect(
        RRect.fromLTRBR(left, 0, left + barWidth, size.height, radius),
        Paint()..color = track,
      );
      final v = values[i];
      if (v <= 0 || max <= 0) continue;
      // A floor so a day with a single count still shows as a bar.
      final h = math.max(size.height * v / max, 4.0) * growth;
      final faded = selected != null && selected != i;
      canvas.drawRRect(
        RRect.fromLTRBR(
          left,
          size.height - h,
          left + barWidth,
          size.height,
          radius,
        ),
        Paint()
          ..color = selected == i
              ? highlight
              : fill.withValues(alpha: faded ? 0.45 : 1),
      );
    }
  }

  @override
  bool shouldRepaint(_BarsPainter old) =>
      old.growth != growth ||
      old.selected != selected ||
      old.max != max ||
      old.fill != fill ||
      old.rtl != rtl ||
      !_sameValues(old.values, values);

  static bool _sameValues(List<int> a, List<int> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }
}

/// A month as a grid of days, each shaded by how much was done on it.
/// Tapping a day opens that day's report.
class HeatCalendar extends StatelessWidget {
  final DateTime month;
  final DateTime today;

  /// 0 for nothing, up to [levels] for the most.
  final int Function(DateTime) level;
  final int levels;
  final ValueChanged<DateTime>? onDay;

  const HeatCalendar({
    super.key,
    required this.month,
    required this.today,
    required this.level,
    this.levels = 4,
    this.onDay,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final colors = AppColors.of(context);
    final days = daysOf(ReportPeriod.month, month);
    // Columns start on Saturday, as the app's weeks do.
    final lead = (days.first.weekday - TasbihPeriod.weekStartsOn) % 7;
    final cells = <DateTime?>[for (var i = 0; i < lead; i++) null, ...days];
    while (cells.length % 7 != 0) {
      cells.add(null);
    }
    final headers = [
      for (var i = 0; i < 7; i++)
        l10n.weekdayShortName((TasbihPeriod.weekStartsOn - 1 + i) % 7),
    ];

    Color shade(int lvl) => lvl <= 0
        ? scheme.outlineVariant.withValues(alpha: 0.35)
        : colors.actionFill.withValues(alpha: 0.25 + 0.75 * lvl / levels);

    final muted = theme.textTheme.labelSmall?.copyWith(
      color: scheme.onSurfaceVariant,
    );
    return Column(
      children: [
        Row(
          children: [
            for (final h in headers)
              Expanded(
                child: Text(h, textAlign: TextAlign.center, style: muted),
              ),
          ],
        ),
        const SizedBox(height: AppSpacing.xs),
        for (var r = 0; r < cells.length ~/ 7; r++)
          Row(
            children: [
              for (var c = 0; c < 7; c++)
                Expanded(
                  child: AspectRatio(
                    aspectRatio: 1,
                    child: _cell(context, cells[r * 7 + c], shade),
                  ),
                ),
            ],
          ),
        const SizedBox(height: AppSpacing.sm),
        Row(
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            Text(l10n.activityLess, style: muted),
            const SizedBox(width: AppSpacing.xs),
            for (var i = 0; i <= levels; i++)
              Container(
                width: 12,
                height: 12,
                margin: const EdgeInsets.symmetric(horizontal: 2),
                decoration: BoxDecoration(
                  color: shade(i),
                  borderRadius: BorderRadius.circular(3),
                ),
              ),
            const SizedBox(width: AppSpacing.xs),
            Text(l10n.activityMore, style: muted),
          ],
        ),
      ],
    );
  }

  Widget _cell(
    BuildContext context,
    DateTime? day,
    Color Function(int) shade,
  ) {
    if (day == null) return const SizedBox.shrink();
    final theme = Theme.of(context);
    final colors = AppColors.of(context);
    final future = day.isAfter(today);
    final lvl = future ? 0 : level(day).clamp(0, levels);
    final isToday = day == today;
    final ink = lvl * 2 >= levels
        ? colors.onActionFill
        : theme.colorScheme.onSurface;
    return Padding(
      padding: const EdgeInsets.all(2),
      child: Material(
        color: future ? Colors.transparent : shade(lvl),
        shape: RoundedRectangleBorder(
          borderRadius: AppRadius.small,
          side: isToday
              ? BorderSide(color: colors.accent, width: 2)
              : BorderSide.none,
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: future || onDay == null ? null : () => onDay!(day),
          child: Center(
            child: Text(
              fmtCount(context, day.day),
              style: theme.textTheme.labelSmall?.copyWith(
                color: future
                    ? theme.colorScheme.onSurfaceVariant.withValues(alpha: 0.5)
                    : ink,
                fontWeight: isToday ? FontWeight.w700 : null,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A labelled bar: what it is, its figure, and how full it is.
class ProgressRow extends StatelessWidget {
  final String label;
  final String value;
  final double fraction;
  final bool done;

  const ProgressRow({
    super.key,
    required this.label,
    required this.value,
    required this.fraction,
    this.done = false,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = AppColors.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs + 2),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodyMedium,
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              if (done) ...[
                Icon(
                  FlutterRemix.checkbox_circle_fill,
                  size: 16,
                  color: colors.success,
                ),
                const SizedBox(width: AppSpacing.xs),
              ],
              Text(
                value,
                style: theme.textTheme.labelLarge?.copyWith(
                  fontFeatures: _tabular,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xs + 2),
          ClipRRect(
            borderRadius: AppRadius.pill,
            child: LinearProgressIndicator(
              value: fraction.clamp(0, 1).toDouble(),
              minHeight: 6,
              color: done ? colors.success : colors.actionFill,
              backgroundColor: theme.colorScheme.outlineVariant.withValues(
                alpha: 0.5,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// The report's "nothing here yet" line, inside a card.
class EmptyNote extends StatelessWidget {
  final String text;

  const EmptyNote({super.key, required this.text});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
      child: Row(
        children: [
          Icon(FlutterRemix.bar_chart_2_line, color: muted, size: 20),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Text(
              text,
              style: theme.textTheme.bodyMedium?.copyWith(color: muted),
            ),
          ),
        ],
      ),
    );
  }
}
