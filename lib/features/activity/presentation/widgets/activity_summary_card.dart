import 'package:flutter/material.dart';
import 'package:flutter_remix/flutter_remix.dart';
import 'package:provider/provider.dart';

import '../../../../core/theme/app_tokens.dart';
import '../../../../core/theme/directional_icons.dart';
import '../../../../core/widgets/accent_tile.dart';
import '../../../../l10n/l10n.dart';
import '../../../tasbih/domain/tasbih_period.dart';
import '../../../tasbih/presentation/tasbih_provider.dart';
import '../../domain/activity_report.dart';
import '../activity_provider.dart';
import '../activity_report_screen.dart';
import 'report_widgets.dart';

/// The Library's way into the Activity Report: one row naming it, with the
/// reader's current streak and today's pages read under it, live.
class ActivitySummaryCard extends StatelessWidget {
  const ActivitySummaryCard({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    ActivityProvider? activity;
    Map<String, Map<String, TasbihDayEntry>> tasbihLog = const {};
    try {
      activity = context.watch<ActivityProvider>();
      tasbihLog = context.watch<TasbihProvider>().dailyLog;
    } on ProviderNotFoundException {
      // A screen pumped on its own in a test: the entry still opens.
    }

    String? streakLine;
    var pagesToday = 0;
    if (activity != null) {
      final report = ActivityReport(
        days: activity.days,
        tasbihLog: tasbihLog,
        khatma: activity.khatma,
        today: activity.now,
      );
      final streak = report.currentStreak(report.activeOn);
      streakLine =
          '${l10n.activityCurrentStreak}: ${l10n.activityDays(streak)}';
      pagesToday = report.pagesOn(report.today);
    }

    return Card(
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: AppRadius.medium,
        side: BorderSide(color: scheme.outlineVariant),
      ),
      child: InkWell(
        onTap: () => ActivityReportScreen.show(context),
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.md,
            vertical: AppSpacing.sm + 2,
          ),
          child: Row(
            children: [
              AccentTile(
                child: Icon(
                  FlutterRemix.bar_chart_box_line,
                  size: AppIconSize.listInline,
                  color: scheme.primary,
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      l10n.activityTitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleSmall,
                    ),
                    if (streakLine != null)
                      Text(
                        streakLine,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                  ],
                ),
              ),
              if (activity != null) ...[
                const SizedBox(width: AppSpacing.sm),
                _TodayPages(pages: pagesToday),
              ],
              const SizedBox(width: AppSpacing.xs),
              Icon(
                DirectionalIcons.forwardChevron,
                color: scheme.onSurfaceVariant,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Today's pages, as a figure with its unit under it.
class _TodayPages extends StatelessWidget {
  final int pages;
  const _TodayPages({required this.pages});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Semantics(
      label: '${context.l10n.activityToday}: '
          '${context.l10n.activityPagesCount(pages)}',
      excludeSemantics: true,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            fmtCount(context, pages),
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          Text(
            context.l10n.activityPages,
            style: theme.textTheme.labelSmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}
