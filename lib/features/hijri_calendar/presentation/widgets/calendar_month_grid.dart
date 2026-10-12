import 'package:flutter/material.dart';

import '../../../../core/theme/app_tokens.dart';
import '../../../../l10n/l10n.dart';
import '../../domain/hijri_date.dart';
import '../hijri_labels.dart';
import 'calendar_day_cell.dart';

/// The weekday-aligned month grid: a header row of short weekday labels
/// (Monday-first, matching [HijriDate.weekday]) followed by one
/// [CalendarDayCell] per day, padded with blanks so the first day lands in
/// its correct column.
class CalendarMonthGrid extends StatelessWidget {
  final HijriDate displayedMonth;
  final HijriDate today;
  final HijriDate selectedDate;
  final bool Function(HijriDate date) hasEvent;
  final bool Function(HijriDate date) hasNote;
  final ValueChanged<HijriDate> onDateSelected;

  const CalendarMonthGrid({
    super.key,
    required this.displayedMonth,
    required this.today,
    required this.selectedDate,
    required this.hasEvent,
    required this.hasNote,
    required this.onDateSelected,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final firstOfMonth = HijriDate(
      year: displayedMonth.year,
      month: displayedMonth.month,
      day: 1,
    );
    final leadingBlanks = firstOfMonth.weekday;
    final daysInMonth = HijriDate.daysInMonth(
      displayedMonth.year,
      displayedMonth.month,
    );
    final totalCells = leadingBlanks + daysInMonth;
    final trailingBlanks = (7 - totalCells % 7) % 7;

    return Column(
      children: [
        Row(
          children: [
            for (final label in [
              for (var weekday = 0; weekday < 7; weekday++)
                context.l10n.weekdayShortName(weekday),
            ])
              Expanded(
                child: Center(
                  child: Text(
                    label,
                    style: Theme.of(context).textTheme.labelLarge?.copyWith(
                      color: scheme.onSurfaceVariant,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: AppSpacing.sm),
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: leadingBlanks + daysInMonth + trailingBlanks,
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 7,
            childAspectRatio: 0.85,
          ),
          itemBuilder: (context, index) {
            if (index < leadingBlanks || index >= leadingBlanks + daysInMonth) {
              return const SizedBox.shrink();
            }
            final day = index - leadingBlanks + 1;
            final date = HijriDate(
              year: displayedMonth.year,
              month: displayedMonth.month,
              day: day,
            );
            return CalendarDayCell(
              date: date,
              isToday: date.isSameDay(today),
              isSelected: date.isSameDay(selectedDate),
              hasEvent: hasEvent(date),
              hasNote: hasNote(date),
              onTap: () => onDateSelected(date),
            );
          },
        ),
      ],
    );
  }
}
