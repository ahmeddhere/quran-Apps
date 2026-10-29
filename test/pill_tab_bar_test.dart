import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_app/core/theme/app_theme.dart';
import 'package:quran_app/core/widgets/pill_tab_bar.dart';

void main() {
  Future<void> pumpTabs(
    WidgetTester tester, {
    TextDirection direction = TextDirection.ltr,
  }) => tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.light,
      home: Directionality(
        textDirection: direction,
        child: DefaultTabController(
          length: 3,
          child: Scaffold(
            appBar: AppBar(
              bottom: const PillTabBar(labels: ['World', 'N.Y.', 'Arts']),
            ),
            body: const TabBarView(
              children: [Text('page 0'), Text('page 1'), Text('page 2')],
            ),
          ),
        ),
      ),
    ),
  );

  TabController controllerOf(WidgetTester tester) =>
      DefaultTabController.of(tester.element(find.byType(PillTabBar)));

  testWidgets('a tap springs to the tab and turns its page', (tester) async {
    await pumpTabs(tester);
    expect(find.text('page 0'), findsOneWidget);

    await tester.tap(find.text('Arts'));
    await tester.pump(const Duration(milliseconds: 100));
    // Mid-flight: still moving, not yet settled.
    expect(tester.hasRunningAnimations, isTrue);

    await tester.pumpAndSettle();
    expect(controllerOf(tester).index, 2);
    expect(find.text('page 2'), findsOneWidget);
  });

  testWidgets('a swipe of the pages carries the selection along', (
    tester,
  ) async {
    await pumpTabs(tester);
    await tester.fling(find.text('page 0'), const Offset(-400, 0), 1000);
    await tester.pumpAndSettle();
    expect(controllerOf(tester).index, 1);
  });

  testWidgets('right-to-left puts the first tab at the right', (tester) async {
    await pumpTabs(tester, direction: TextDirection.rtl);
    final first = tester.getCenter(find.text('World'));
    final last = tester.getCenter(find.text('Arts'));
    expect(first.dx, greaterThan(last.dx));

    await tester.tap(find.text('Arts'));
    await tester.pumpAndSettle();
    expect(controllerOf(tester).index, 2);
  });
}
