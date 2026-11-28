import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_tokens.dart';
import '../../../../l10n/l10n.dart';
import '../../../hijri_calendar/presentation/hijri_labels.dart';
import '../../../quran/presentation/quran_labels.dart';
import '../../domain/prayer_alerts.dart';
import '../../domain/prayer_times_calculator.dart';
import '../prayer_times_labels.dart';

/// The week or month view as a real timetable. Each prayer owns two
/// columns of its own — Aadhan and Iqamah — under a two-level heading (the
/// prayer's name over "Aadhan | Iqamah"), and every day is one row.
///
/// Ten time columns don't fit a phone, so the day column stays pinned at the
/// start while the prayers scroll sideways under it. Today's row is tinted
/// and edged in the accent; days already gone step back. A month opens
/// scrolled down to today.
class PrayerScheduleTable extends StatefulWidget {
  final List<PrayerDay> days;
  final DateTime today;

  const PrayerScheduleTable({
    super.key,
    required this.days,
    required this.today,
  });

  @override
  State<PrayerScheduleTable> createState() => _PrayerScheduleTableState();
}

class _PrayerScheduleTableState extends State<PrayerScheduleTable> {
  final _todayKey = GlobalKey();

  static const double _dateWidth = 68;
  static const double _cellWidth = 58;
  static const double _groupHeadHeight = 30;
  static const double _subHeadHeight = 26;
  static const double _rowHeight = 50;
  static final _prayers = [
    for (final p in Prayer.values)
      if (p.isPrayer) p,
  ];

  @override
  void initState() {
    super.initState();
    final index = widget.days.indexWhere((d) => _sameDay(d.date, widget.today));
    if (index > 3) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final ctx = _todayKey.currentContext;
        if (ctx == null || !ctx.mounted) return;
        Scrollable.ensureVisible(
          ctx,
          alignment: 0.35,
          duration: AppMotion.duration(ctx, AppMotion.slow),
          curve: AppMotion.emphasized,
        );
      });
    }
  }

  static bool _sameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final colors = AppColors.of(context);
    final l10n = context.l10n;
    final line = scheme.outlineVariant;
    final faint = line.withValues(alpha: 0.5);
    final startOfToday = DateTime(
      widget.today.year,
      widget.today.month,
      widget.today.day,
    );
    const tabular = [FontFeature.tabularFigures()];

    final groupStyle = theme.textTheme.labelLarge?.copyWith(
      color: scheme.onSurface,
      fontWeight: FontWeight.w700,
    );
    final subStyle = theme.textTheme.labelSmall?.copyWith(
      color: scheme.onSurfaceVariant,
      fontWeight: FontWeight.w600,
    );

    bool isToday(PrayerDay d) => _sameDay(d.date, widget.today);
    bool isPast(PrayerDay d) => d.date.isBefore(startOfToday);

    // One day's band: the tint for today, the dimming for the past, and a
    // hairline under it. Shared by the pinned column and the scrolling grid
    // so both halves of a row always match.
    Widget band(PrayerDay d, Widget child, {bool edge = false, Key? key}) {
      final today = isToday(d);
      return Opacity(
        key: key,
        opacity: isPast(d) ? 0.5 : 1,
        child: Container(
          height: _rowHeight,
          decoration: BoxDecoration(
            color: today ? colors.tint : null,
            border: BorderDirectional(
              bottom: BorderSide(color: faint),
              start: edge && today
                  ? BorderSide(color: colors.accent, width: 3)
                  : BorderSide.none,
            ),
          ),
          child: child,
        ),
      );
    }

    Widget cell(String text, TextStyle? style, {bool groupEnd = false}) =>
        Container(
          width: _cellWidth,
          alignment: Alignment.center,
          decoration: groupEnd
              ? BoxDecoration(
                  border: BorderDirectional(end: BorderSide(color: faint)),
                )
              : null,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(text, style: style),
          ),
        );

    final pinned = Column(
      children: [
        Container(
          height: _groupHeadHeight + _subHeadHeight,
          alignment: AlignmentDirectional.centerStart,
          padding: const EdgeInsetsDirectional.only(start: AppSpacing.md),
          decoration: BoxDecoration(
            border: Border(bottom: BorderSide(color: line)),
          ),
          child: Text(l10n.prayerScheduleDay, style: subStyle),
        ),
        for (final d in widget.days)
          band(
            d,
            key: isToday(d) ? _todayKey : null,
            edge: true,
            Padding(
              padding: EdgeInsetsDirectional.only(
                start: isToday(d) ? AppSpacing.md - 3 : AppSpacing.md,
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    localizeDigits('${d.date.day}', l10n),
                    style: theme.textTheme.titleSmall?.copyWith(
                      color: isToday(d) ? colors.accent : scheme.onSurface,
                      fontWeight: FontWeight.w800,
                      height: 1.1,
                      fontFeatures: tabular,
                    ),
                  ),
                  Text(
                    l10n.weekdayName(d.date.weekday - 1),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );

    final grid = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Level 1: each prayer's name, spanning its two columns.
        Row(
          children: [
            for (final p in _prayers)
              Container(
                width: _cellWidth * 2,
                height: _groupHeadHeight,
                alignment: Alignment.bottomCenter,
                decoration: BoxDecoration(
                  border: BorderDirectional(end: BorderSide(color: faint)),
                ),
                child: Text(l10n.prayerName(p), style: groupStyle),
              ),
          ],
        ),
        // Level 2: "Aadhan | Iqamah" under every prayer.
        Container(
          height: _subHeadHeight,
          decoration: BoxDecoration(
            border: Border(bottom: BorderSide(color: line)),
          ),
          child: Row(
            children: [
              for (final _ in _prayers) ...[
                cell(l10n.prayerColumnAdhan, subStyle),
                cell(l10n.prayerColumnIqamah, subStyle, groupEnd: true),
              ],
            ],
          ),
        ),
        for (final d in widget.days)
          band(
            d,
            Row(
              children: [
                for (final p in _prayers) ...[
                  cell(
                    formatPrayerTimeCompact(context, d[p]),
                    theme.textTheme.bodyMedium?.copyWith(
                      color: scheme.onSurface,
                      fontWeight: isToday(d)
                          ? FontWeight.w800
                          : FontWeight.w600,
                      fontFeatures: tabular,
                    ),
                  ),
                  cell(
                    formatPrayerTimeCompact(
                      context,
                      IqamahConfig.iqamahFor(p, d[p])!,
                    ),
                    theme.textTheme.bodyMedium?.copyWith(
                      color: isToday(d)
                          ? colors.accent
                          : scheme.onSurfaceVariant,
                      fontWeight: FontWeight.w600,
                      fontFeatures: tabular,
                    ),
                    groupEnd: true,
                  ),
                ],
              ],
            ),
          ),
      ],
    );

    return Container(
      decoration: BoxDecoration(
        color: theme.cardTheme.color ?? scheme.surface,
        borderRadius: AppRadius.large,
        border: Border.all(color: line),
      ),
      clipBehavior: Clip.antiAlias,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: _dateWidth,
            decoration: BoxDecoration(
              border: BorderDirectional(end: BorderSide(color: line)),
            ),
            child: pinned,
          ),
          Expanded(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: grid,
            ),
          ),
        ],
      ),
    );
  }
}
