import 'package:flutter/material.dart';
import 'package:flutter_remix/flutter_remix.dart';
import 'package:provider/provider.dart';

import '../../../../core/theme/app_tokens.dart';
import '../../../../core/widgets/status_pill.dart';
import '../../../../l10n/l10n.dart';
import '../../domain/hijri_date.dart';
import '../../domain/islamic_event.dart';
import '../hijri_calendar_provider.dart';
import '../hijri_labels.dart';

/// The bottom sheet a day cell opens: its full Hijri and Gregorian dates,
/// weekday, any Islamic occasions falling on it, and an editable personal
/// note. Reads live from [HijriCalendarProvider] via [Consumer] so editing
/// the note updates the dot on the grid cell underneath without closing
/// the sheet.
class DateDetailsSheet extends StatelessWidget {
  final HijriDate date;

  const DateDetailsSheet({super.key, required this.date});

  static Future<void> show(BuildContext context, HijriDate date) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => DateDetailsSheet(date: date),
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final gregorian = date.toGregorian();

    return Consumer<HijriCalendarProvider>(
      builder: (context, provider, _) {
        final events = provider.eventsOn(date);
        final isToday = date.isSameDay(provider.today);

        return SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.xl,
              0,
              AppSpacing.xl,
              AppSpacing.xl,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            context.l10n.hijriDate(date),
                            style: textTheme.titleLarge,
                          ),
                          // In Arabic the line above already names the month.
                          if (Localizations.localeOf(context).languageCode !=
                              'ar') ...[
                            const SizedBox(height: 2),
                            Text(
                              date.monthNameArabic,
                              textDirection: TextDirection.rtl,
                              style: textTheme.bodyMedium?.copyWith(
                                color: scheme.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    if (isToday)
                      StatusPill(
                        label: context.l10n.commonToday,
                        tone: StatusTone.primary,
                        filled: true,
                      ),
                  ],
                ),
                const SizedBox(height: AppSpacing.sm),
                Text(
                  context.l10n.calendarWeekdayDate(
                    context.l10n.weekdayName(date.weekday),
                    context.l10n.gregorianDate(gregorian),
                  ),
                  style: textTheme.bodyMedium?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
                if (events.isNotEmpty) ...[
                  const SizedBox(height: AppSpacing.lg),
                  ...events.map((event) => _EventRow(event: event)),
                ],
                const SizedBox(height: AppSpacing.lg),
                Text(context.l10n.commonNote, style: textTheme.titleSmall),
                const SizedBox(height: AppSpacing.sm),
                _NoteField(date: date, provider: provider),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _EventRow extends StatelessWidget {
  final ResolvedIslamicEvent event;

  const _EventRow({required this.event});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return Container(
      margin: const EdgeInsets.only(bottom: AppSpacing.sm),
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: scheme.tertiary.withValues(alpha: 0.1),
        borderRadius: AppRadius.medium,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            FlutterRemix.star_smile_line,
            size: AppIconSize.small,
            color: scheme.tertiary,
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  context.l10n.eventName(event.event),
                  style: textTheme.titleSmall?.copyWith(color: scheme.tertiary),
                ),
                const SizedBox(height: 2),
                Text(
                  context.l10n.eventDescription(event.event),
                  style: textTheme.bodySmall,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _NoteField extends StatefulWidget {
  final HijriDate date;
  final HijriCalendarProvider provider;

  const _NoteField({required this.date, required this.provider});

  @override
  State<_NoteField> createState() => _NoteFieldState();
}

class _NoteFieldState extends State<_NoteField> {
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(
      text: widget.provider.noteFor(widget.date) ?? '',
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: _controller,
      maxLines: 3,
      minLines: 1,
      decoration: InputDecoration(
        hintText: context.l10n.calendarNoteHint,
        border: const OutlineInputBorder(borderRadius: AppRadius.medium),
      ),
      onChanged: (value) => widget.provider.saveNote(widget.date, value),
    );
  }
}
