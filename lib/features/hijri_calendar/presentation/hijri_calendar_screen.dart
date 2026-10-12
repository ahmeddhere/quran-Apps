import 'package:flutter/material.dart';
import 'package:flutter_remix/flutter_remix.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/theme/directional_icons.dart';
import '../../../core/widgets/sheet_body.dart';
import '../../../l10n/l10n.dart';
import '../domain/hijri_date.dart';
import 'hijri_calendar_provider.dart';
import 'hijri_labels.dart';
import 'widgets/calendar_month_grid.dart';
import 'widgets/date_details_sheet.dart';
import 'widgets/upcoming_events_list.dart';

/// The Hijri Calendar tool: a month grid of the calculated (tabular) Islamic
/// calendar alongside its Gregorian equivalent, Islamic occasions marked on
/// their days, and a details sheet for any day the reader taps.
///
/// All conversion happens on-device (see [HijriDate]) and every date shown
/// is offline — the whole tool works with no network connection.
class HijriCalendarScreen extends StatelessWidget {
  const HijriCalendarScreen({super.key});

  static Future<void> show(BuildContext context) {
    return Navigator.of(
      context,
    ).push(MaterialPageRoute(builder: (_) => const HijriCalendarScreen()));
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<HijriCalendarProvider>();
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final month = provider.displayedMonth;
    final isCurrentMonth = month.isSameMonth(provider.today);

    return Scaffold(
      appBar: AppBar(
        title: Text(context.l10n.calendarTitle),
        actions: [
          TextButton(
            onPressed: isCurrentMonth ? null : provider.goToToday,
            child: Text(context.l10n.commonToday),
          ),
        ],
      ),
      body: SheetBody(
        child: SafeArea(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.xl,
              AppSpacing.md,
              AppSpacing.xl,
              AppSpacing.xxl,
            ),
            children: [
              _TodayHero(today: provider.today),
              const SizedBox(height: AppSpacing.xl),
              _MonthHeader(
                month: month,
                onPrevious: provider.goToPreviousMonth,
                onNext: provider.goToNextMonth,
              ),
              const SizedBox(height: AppSpacing.lg),
              AnimatedSwitcher(
                duration: AppMotion.duration(context, AppMotion.standard),
                switchInCurve: AppMotion.enter,
                switchOutCurve: AppMotion.exit,
                transitionBuilder: (child, animation) => FadeTransition(
                  opacity: animation,
                  child: SlideTransition(
                    position: Tween<Offset>(
                      begin: const Offset(0, 0.02),
                      end: Offset.zero,
                    ).animate(animation),
                    child: child,
                  ),
                ),
                child: CalendarMonthGrid(
                  key: ValueKey('${month.year}-${month.month}'),
                  displayedMonth: month,
                  today: provider.today,
                  selectedDate: provider.selectedDate,
                  hasEvent: (date) => provider.eventsOn(date).isNotEmpty,
                  hasNote: (date) => provider.noteFor(date) != null,
                  onDateSelected: (date) {
                    provider.selectDate(date);
                    DateDetailsSheet.show(context, date);
                  },
                ),
              ),
              const SizedBox(height: AppSpacing.xl),
              Container(
                padding: const EdgeInsets.all(AppSpacing.md),
                decoration: BoxDecoration(
                  color: scheme.surfaceContainerHighest.withValues(alpha: 0.5),
                  borderRadius: AppRadius.medium,
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      FlutterRemix.information_line,
                      size: AppIconSize.small,
                      color: scheme.onSurfaceVariant,
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: Text(
                        context.l10n.calendarDisclaimer,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.xxl),
              Text(
                context.l10n.calendarUpcoming,
                style: theme.textTheme.titleSmall,
              ),
              const SizedBox(height: AppSpacing.md),
              UpcomingEventsList(
                today: provider.today,
                events: provider.upcomingEvents,
                onEventTap: (date) {
                  provider.selectDate(date);
                  DateDetailsSheet.show(context, date);
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Today's Hijri date, large - the first thing the screen answers. Always
/// shows the real today, whichever month the grid is browsing.
class _TodayHero extends StatelessWidget {
  final HijriDate today;

  const _TodayHero({required this.today});

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final textTheme = Theme.of(context).textTheme;
    final colors = AppColors.of(context);
    final onFill = colors.onActionFill;

    return Semantics(
      container: true,
      label: '${l10n.weekdayName(today.weekday)}, ${l10n.hijriDate(today)}',
      child: ExcludeSemantics(
        child: Container(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.xl,
            vertical: AppSpacing.lg,
          ),
          decoration: BoxDecoration(
            color: colors.actionFill,
            borderRadius: AppRadius.large,
          ),
          child: Row(
            children: [
              Text(
                '${today.day}',
                style: textTheme.displayMedium?.copyWith(
                  color: onFill,
                  fontWeight: FontWeight.w800,
                  height: 1,
                ),
              ),
              const SizedBox(width: AppSpacing.lg),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      l10n.calendarMonthYear(
                        l10n.hijriMonthName(today.month),
                        today.year,
                      ),
                      style: textTheme.titleMedium?.copyWith(
                        color: onFill,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${l10n.weekdayName(today.weekday)} - '
                      '${l10n.gregorianDate(today.toGregorian())}',
                      style: textTheme.bodyMedium?.copyWith(
                        color: onFill.withValues(alpha: 0.78),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MonthHeader extends StatelessWidget {
  final HijriDate month;
  final VoidCallback onPrevious;
  final VoidCallback onNext;

  const _MonthHeader({
    required this.month,
    required this.onPrevious,
    required this.onNext,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final gregorianStart = HijriDate(
      year: month.year,
      month: month.month,
      day: 1,
    ).toGregorian();
    final gregorianEnd = HijriDate(
      year: month.year,
      month: month.month,
      day: HijriDate.daysInMonth(month.year, month.month),
    ).toGregorian();
    final l10n = context.l10n;
    final gregorianRange = gregorianStart.month == gregorianEnd.month
        ? l10n.calendarGregorianRangeSameMonth(
            l10n.gregorianMonthName(gregorianStart.month),
            gregorianStart.day,
            gregorianEnd.day,
            gregorianStart.year,
          )
        : l10n.calendarGregorianRangeCrossMonth(
            l10n.gregorianMonthName(gregorianStart.month),
            gregorianStart.day,
            l10n.gregorianMonthName(gregorianEnd.month),
            gregorianEnd.day,
            gregorianEnd.year,
          );
    // In Arabic the title already is the Arabic month name.
    final showArabicName = Localizations.localeOf(context).languageCode != 'ar';

    return Row(
      children: [
        IconButton(
          icon: const Icon(DirectionalIcons.backChevron),
          tooltip: l10n.calendarPreviousMonth,
          onPressed: onPrevious,
        ),
        Expanded(
          child: Column(
            children: [
              Text(
                l10n.calendarMonthYear(
                  l10n.hijriMonthName(month.month),
                  month.year,
                ),
                textAlign: TextAlign.center,
                style: theme.textTheme.titleLarge,
              ),
              if (showArabicName) ...[
                const SizedBox(height: 2),
                Text(
                  month.monthNameArabic,
                  textAlign: TextAlign.center,
                  textDirection: TextDirection.rtl,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ],
              const SizedBox(height: 2),
              Text(
                gregorianRange,
                textAlign: TextAlign.center,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
        IconButton(
          icon: const Icon(DirectionalIcons.forwardChevron),
          tooltip: l10n.calendarNextMonth,
          onPressed: onNext,
        ),
      ],
    );
  }
}
