// The Mushaf index's ⋮ menu, exercised on its own.
//
// It used to carry a single row — "Go to page…" — with no heading and nothing
// to group; Search and Dark Mode were reachable only from the reader, or (for
// Search) from a bar icon a reader had to already know was there. It is now
// the same sheet the reader's menu is, so the two read as one menu reached
// from two places.

import 'package:flutter/material.dart';
import 'package:flutter_remix/flutter_remix.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:quran_app/core/theme/app_theme.dart';
import 'package:quran_app/core/widgets/accent_tile.dart';
import 'package:quran_app/features/home/presentation/widgets/index_menu_button.dart';

void main() {
  /// A bare index-like bar carrying nothing but the menu button, on a handset
  /// viewport — Material caps a modal sheet at 640dp wide and 9/16 of the
  /// height, and this menu is for a phone.
  Future<List<IndexMenuAction>> pumpBar(
    WidgetTester tester, {
    Brightness brightness = Brightness.light,
  }) async {
    final selected = <IndexMenuAction>[];

    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 844);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        darkTheme: AppTheme.dark,
        themeMode: brightness == Brightness.dark
            ? ThemeMode.dark
            : ThemeMode.light,
        home: Scaffold(
          appBar: AppBar(
            title: const Text('Quran'),
            actions: [IndexMenuButton(onSelected: selected.add)],
          ),
          body: const SizedBox.expand(child: Text('the index')),
        ),
      ),
    );
    return selected;
  }

  Future<void> openMenu(WidgetTester tester) async {
    await tester.tap(find.byIcon(FlutterRemix.more_2_fill));
    await tester.pumpAndSettle();
  }

  Finder rowFor(String label) =>
      find.ancestor(of: find.text(label), matching: find.byType(InkWell)).first;

  testWidgets('offers Search, Go to page and Dark Mode', (tester) async {
    await pumpBar(tester);
    await openMenu(tester);

    expect(find.text('Search'), findsOneWidget);
    expect(find.text('Go to page…'), findsOneWidget);
    expect(find.text('Dark Mode'), findsOneWidget);
    expect(find.text('Settings'), findsOneWidget);
  });

  testWidgets('every entry carries an icon and a description', (tester) async {
    await pumpBar(tester);
    await openMenu(tester);

    expect(
      find.descendant(
        of: find.byType(BottomSheet),
        matching: find.byType(AccentTile),
      ),
      findsNWidgets(4),
    );
    expect(find.byIcon(FlutterRemix.search_line), findsOneWidget);
    expect(find.byIcon(FlutterRemix.book_2_line), findsOneWidget);
    expect(find.byIcon(FlutterRemix.sun_line), findsOneWidget);
    expect(find.byIcon(FlutterRemix.settings_3_line), findsOneWidget);

    expect(find.text('Find a surah by name or number'), findsOneWidget);
    expect(find.text('Jump to a page, surah or verse'), findsOneWidget);
    expect(find.text('Invert the page for low light'), findsOneWidget);
    expect(find.text('All display preferences'), findsOneWidget);
  });

  testWidgets('groups the actions under the reader’s own headings', (
    tester,
  ) async {
    await pumpBar(tester);
    await openMenu(tester);

    expect(find.text('Navigate'), findsOneWidget);
    expect(find.text('Display'), findsOneWidget);
    expect(
      tester.getRect(find.text('Navigate')).bottom,
      lessThanOrEqualTo(tester.getRect(find.text('Search')).top),
    );
  });

  testWidgets('rows clear the 48dp minimum tap target', (tester) async {
    await pumpBar(tester);
    await openMenu(tester);

    for (final label in ['Search', 'Go to page…', 'Dark Mode', 'Settings']) {
      expect(
        tester.getRect(rowFor(label)).height,
        greaterThanOrEqualTo(48),
        reason: '"$label" is under the minimum tap target',
      );
    }
  });

  testWidgets('every row reports its action and closes the menu', (
    tester,
  ) async {
    for (final (label, action) in [
      ('Search', IndexMenuAction.search),
      ('Go to page…', IndexMenuAction.goToPage),
      ('Dark Mode', IndexMenuAction.darkMode),
    ]) {
      final selected = await pumpBar(tester);
      await openMenu(tester);

      await tester.tap(find.text(label));
      await tester.pumpAndSettle();

      expect(selected, [action]);
      expect(find.text(label), findsNothing, reason: 'menu should close');
    }
  });

  testWidgets('Dark Mode shows the state it is in', (tester) async {
    await pumpBar(tester, brightness: Brightness.dark);
    await openMenu(tester);

    expect(tester.widget<Switch>(find.byType(Switch).first).value, isTrue);
    expect(find.byIcon(FlutterRemix.moon_line), findsOneWidget);
  });

  testWidgets('the switch takes the same path as the row', (tester) async {
    final selected = await pumpBar(tester);
    await openMenu(tester);

    await tester.tap(find.byType(Switch).first);
    await tester.pumpAndSettle();

    expect(selected, [IndexMenuAction.darkMode]);
  });

  testWidgets('an outside tap closes the menu and nothing else', (
    tester,
  ) async {
    final selected = await pumpBar(tester);
    await openMenu(tester);
    expect(find.text('Search'), findsOneWidget);

    await tester.tapAt(const Offset(195, 120));
    await tester.pumpAndSettle();

    expect(find.text('Search'), findsNothing);
    expect(selected, isEmpty, reason: 'no action should fire');
    expect(find.text('the index'), findsOneWidget);
  });
}
