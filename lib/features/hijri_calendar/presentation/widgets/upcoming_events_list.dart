import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_tokens.dart';
import '../../../../l10n/l10n.dart';
import '../../domain/hijri_date.dart';
import '../../domain/islamic_event.dart';
import '../hijri_labels.dart';

/// The "Upcoming" section under the grid: the next few Islamic occasions
/// from today, each with a day-count and its Hijri/Gregorian dates.
class UpcomingEventsList extends StatelessWidget {
  final HijriDate today;
  final List<ResolvedIslamicEvent> events;
  final ValueChanged<HijriDate> onEventTap;

  const UpcomingEventsList({
    super.key,
    required this.today,
    required this.events,
    required this.onEventTap,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final event in events)
          _EventTile(today: today, event: event, onTap: onEventTap),
      ],
    );
  }
}

class _EventTile extends StatelessWidget {
  final HijriDate today;
  final ResolvedIslamicEvent event;
  final ValueChanged<HijriDate> onTap;

  const _EventTile({
    required this.today,
    required this.event,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final colors = AppColors.of(context);
    final gregorian = event.gregorianDate;
    final daysAway = event.date
        .toGregorian()
        .difference(today.toGregorian())
        .inDays;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () => onTap(event.date),
        borderRadius: AppRadius.medium,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
          child: Row(
            children: [
              // The occasion's Hijri day, so the list reads as a run of dates.
              Container(
                width: 48,
                height: 48,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: colors.tint,
                  borderRadius: AppRadius.medium,
                ),
                child: Text(
                  '${event.date.day}',
                  style: textTheme.titleMedium?.copyWith(
                    color: scheme.onSurface,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      context.l10n.eventName(event.event),
                      style: textTheme.titleSmall,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      context.l10n.calendarEventDates(
                        context.l10n.hijriDate(event.date),
                        context.l10n.gregorianDate(gregorian),
                      ),
                      style: textTheme.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Text(
                daysAway == 0
                    ? context.l10n.commonToday
                    : context.l10n.calendarInDays(daysAway),
                style: textTheme.labelLarge?.copyWith(
                  color: daysAway == 0
                      ? scheme.onSurface
                      : scheme.onSurfaceVariant,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
