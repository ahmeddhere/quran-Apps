import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_tokens.dart';
import '../../domain/hijri_date.dart';

/// One day cell in the month grid: the Hijri day number, its Gregorian day
/// number underneath, and a small dot when the day carries an Islamic
/// occasion. Today gets a quiet tint, the selected day the filled state.
class CalendarDayCell extends StatefulWidget {
  final HijriDate date;
  final bool isToday;
  final bool isSelected;
  final bool hasEvent;
  final bool hasNote;
  final VoidCallback onTap;

  const CalendarDayCell({
    super.key,
    required this.date,
    required this.isToday,
    required this.isSelected,
    required this.hasEvent,
    required this.hasNote,
    required this.onTap,
  });

  @override
  State<CalendarDayCell> createState() => _CalendarDayCellState();
}

class _CalendarDayCellState extends State<CalendarDayCell> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final colors = AppColors.of(context);
    final isSelected = widget.isSelected;
    final isToday = widget.isToday;

    // Selected is the one filled state; today is a quiet tint, so the two stay
    // distinguishable without a second accent.
    final Color background = isSelected
        ? colors.actionFill
        : isToday
        ? colors.tint
        : Colors.transparent;
    final Color foreground = isSelected
        ? colors.onActionFill
        : scheme.onSurface;
    final Color gregorianColor = isSelected
        ? colors.onActionFill.withValues(alpha: 0.75)
        : scheme.onSurfaceVariant;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: widget.onTap,
        onHighlightChanged: (value) => setState(() => _pressed = value),
        borderRadius: AppRadius.medium,
        child: AnimatedScale(
          scale: _pressed ? 0.94 : 1,
          duration: AppMotion.duration(context, AppMotion.press),
          curve: AppMotion.enter,
          child: AnimatedContainer(
            duration: AppMotion.duration(context, AppMotion.press),
            curve: AppMotion.enter,
            margin: const EdgeInsets.all(2),
            decoration: BoxDecoration(
              color: background,
              borderRadius: AppRadius.medium,
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  '${widget.date.day}',
                  style: textTheme.titleSmall?.copyWith(
                    color: foreground,
                    fontWeight: isToday || isSelected
                        ? FontWeight.w800
                        : FontWeight.w500,
                  ),
                ),
                Text(
                  '${widget.date.toGregorian().day}',
                  // labelSmall's 11 rather than a bespoke 10: the smallest
                  // step of the type scale, still under the Hijri day it
                  // annotates.
                  style: textTheme.labelSmall?.copyWith(
                    color: gregorianColor,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 2),
                SizedBox(
                  height: 5,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (widget.hasEvent)
                        _Dot(
                          color: isSelected
                              ? colors.onActionFill
                              : scheme.primary,
                        ),
                      if (widget.hasEvent && widget.hasNote)
                        const SizedBox(width: 3),
                      if (widget.hasNote)
                        _Dot(
                          color: isSelected
                              ? colors.onActionFill.withValues(alpha: 0.75)
                              : scheme.onSurfaceVariant,
                        ),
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

class _Dot extends StatelessWidget {
  final Color color;

  const _Dot({required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 5,
      height: 5,
      decoration: BoxDecoration(color: color, shape: BoxShape.circle),
    );
  }
}
