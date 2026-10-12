import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_app/features/hijri_calendar/presentation/widgets/calendar_day_cell.dart';
import 'package:quran_app/features/hijri_calendar/presentation/widgets/date_details_sheet.dart';
import 'package:provider/provider.dart';
import 'package:quran_app/core/theme/app_theme.dart';
import 'package:quran_app/features/hijri_calendar/data/calendar_note_repository_impl.dart';
import 'package:quran_app/features/hijri_calendar/presentation/hijri_calendar_provider.dart';
import 'package:quran_app/features/hijri_calendar/presentation/hijri_calendar_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<HijriCalendarProvider> _buildProvider() async {
  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();
  return HijriCalendarProvider(CalendarNoteRepositoryImpl(prefs));
}

Widget _wrap(HijriCalendarProvider provider, {required ThemeData theme}) {
  return ChangeNotifierProvider.value(
    value: provider,
    child: MaterialApp(theme: theme, home: const HijriCalendarScreen()),
  );
}

void main() {
  testWidgets('renders the current month grid without overflow in light mode', (
    tester,
  ) async {
    final provider = await _buildProvider();
    await tester.pumpWidget(_wrap(provider, theme: AppTheme.light));
    await tester.pumpAndSettle();

    expect(find.byType(HijriCalendarScreen), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('renders without overflow in dark mode', (tester) async {
    final provider = await _buildProvider();
    await tester.pumpWidget(_wrap(provider, theme: AppTheme.dark));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
  });

  testWidgets('renders on a narrow phone width without overflow', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final provider = await _buildProvider();
    await tester.pumpWidget(_wrap(provider, theme: AppTheme.light));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
  });

  testWidgets('next/previous month buttons update the displayed month', (
    tester,
  ) async {
    final provider = await _buildProvider();
    await tester.pumpWidget(_wrap(provider, theme: AppTheme.light));
    await tester.pumpAndSettle();

    final startMonth = provider.displayedMonth;
    await tester.tap(find.byTooltip('Next month'));
    await tester.pumpAndSettle();
    expect(provider.displayedMonth, startMonth.addMonths(1));

    await tester.tap(find.byTooltip('Previous month'));
    await tester.pumpAndSettle();
    expect(provider.displayedMonth, startMonth);
  });

  testWidgets('tapping a day opens the details sheet with its Hijri date', (
    tester,
  ) async {
    final provider = await _buildProvider();
    await tester.pumpWidget(_wrap(provider, theme: AppTheme.light));
    await tester.pumpAndSettle();

    final cell = find
        .descendant(
          of: find.byType(CalendarDayCell),
          matching: find.text('${provider.today.day}'),
        )
        .first;
    await tester.ensureVisible(cell);
    await tester.pumpAndSettle();
    await tester.tap(cell);
    await tester.pumpAndSettle();

    expect(
      find.descendant(
        of: find.byType(DateDetailsSheet),
        matching: find.textContaining('${provider.today.year} AH'),
      ),
      findsOneWidget,
    );
  });

  testWidgets('Today button is disabled while viewing the current month', (
    tester,
  ) async {
    final provider = await _buildProvider();
    await tester.pumpWidget(_wrap(provider, theme: AppTheme.light));
    await tester.pumpAndSettle();

    final button = tester.widget<TextButton>(
      find.widgetWithText(TextButton, 'Today'),
    );
    expect(button.onPressed, isNull);

    await tester.tap(find.byTooltip('Next month'));
    await tester.pumpAndSettle();

    final buttonAfter = tester.widget<TextButton>(
      find.widgetWithText(TextButton, 'Today'),
    );
    expect(buttonAfter.onPressed, isNotNull);

    await tester.tap(find.widgetWithText(TextButton, 'Today'));
    await tester.pumpAndSettle();
    expect(provider.displayedMonth, provider.today);
  });
}
