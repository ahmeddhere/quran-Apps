// The reader's index menu, exercised on its own.
//
// It is a bottom sheet: it meets the bottom edge of the screen (where the
// thumb already is, rather than the corner the button sits in), spans the
// full width, groups its actions under headings, gives every action an icon
// and a tap target past the 48dp minimum, and takes its surface from the
// theme so it is the same sheet wherever it was opened from.
//
// The menu is opened by [showReaderMenu] now rather than by a widget of its
// own — the top bar draws the button, so that it matches the actions beside
// it — and it carries the three reading modes the bar shed when it was cut to
// four actions.

import 'package:flutter/material.dart';
import 'package:flutter_remix/flutter_remix.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:quran_app/core/theme/app_theme.dart';
import 'package:quran_app/core/widgets/accent_tile.dart';
import 'package:quran_app/features/quran/presentation/widgets/reader_menu_button.dart';

void main() {
  /// A bare reader-like bar carrying nothing but the menu button. The real
  /// themes are used rather than a stub, so the sheet is checked against the
  /// surface the app actually gives it.
  ///
  /// The viewport is a handset rather than the 800x600 default: Material caps
  /// a modal sheet at 640dp wide and at 9/16 of the height, so on the default
  /// viewport the sheet is neither full width nor free to size itself to its
  /// content — and this menu is for a phone.
  Future<List<ReaderMenuAction>> pumpBar(
    WidgetTester tester, {
    Brightness brightness = Brightness.light,
  }) async {
    final selected = <ReaderMenuAction>[];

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
            title: const Text('reader'),
            actions: [
              // Stands in for the top bar's leading button: this test is
              // about the sheet, not about who opened it.
              Builder(
                builder: (context) => IconButton(
                  icon: const Icon(FlutterRemix.more_2_fill),
                  onPressed: () => showReaderMenu(
                    context,
                    onSelected: selected.add,
                    autoScrollActive: false,
                    translationActive: false,
                    autoScrollSpeedLabel: '1x',
                    subacActive: false,
                  ),
                ),
              ),
            ],
          ),
          body: const SizedBox.expand(child: Text('mushaf page')),
        ),
      ),
    );
    return selected;
  }

  Future<void> openMenu(WidgetTester tester) async {
    await tester.tap(find.byIcon(FlutterRemix.more_2_fill));
    await tester.pumpAndSettle();
  }

  /// The Material that paints the sheet.
  Finder sheetSurfaceFinder() => find
      .descendant(of: find.byType(BottomSheet), matching: find.byType(Material))
      .first;

  /// The tappable strip for one labelled row.
  Finder rowFor(String label) =>
      find.ancestor(of: find.text(label), matching: find.byType(InkWell)).first;

  /// The switch belonging to one labelled row. Addressed through the row
  /// rather than by position: the sheet carries three switches now.
  Finder switchFor(String label) =>
      find.descendant(of: rowFor(label), matching: find.byType(Switch));

  // ---- actions ------------------------------------------------------------

  testWidgets('offers every reader action, and reports the tap', (
    tester,
  ) async {
    final selected = await pumpBar(tester);
    await openMenu(tester);

    expect(find.text('Search'), findsOneWidget);
    expect(find.text('Go To Page'), findsOneWidget);
    expect(find.text('Bookmarks'), findsOneWidget);
    expect(find.text('Auto Scroll'), findsOneWidget);
    expect(find.text('Translation'), findsOneWidget);
    expect(find.text('Dark Mode'), findsOneWidget);
    expect(find.text('Settings'), findsOneWidget);
    expect(find.text('Audio'), findsOneWidget);
    expect(find.text('Memorize'), findsOneWidget);

    // Both only appear while the mode they configure is actually running.
    expect(find.textContaining('Speed'), findsNothing);
    expect(find.text('Change translation'), findsNothing);

    await tester.tap(find.text('Go To Page'));
    await tester.pumpAndSettle();

    expect(selected, [ReaderMenuAction.goToPage]);
    expect(find.text('Go To Page'), findsNothing, reason: 'menu should close');
  });

  testWidgets('groups the actions under headings', (tester) async {
    await pumpBar(tester);
    await openMenu(tester);

    expect(find.text('Navigate'), findsOneWidget);
    expect(find.text('Reading Mode'), findsOneWidget);
    expect(find.text('Display'), findsOneWidget);
    expect(find.text('More'), findsOneWidget);

    // The heading sits above the actions it introduces.
    expect(
      tester.getRect(find.text('Navigate')).bottom,
      lessThanOrEqualTo(tester.getRect(find.text('Search')).top),
    );
  });

  testWidgets('every entry carries an icon and a description', (tester) async {
    await pumpBar(tester);
    await openMenu(tester);

    // One accent tile per row, each holding the action's glyph.
    expect(
      find.descendant(
        of: find.byType(BottomSheet),
        matching: find.byType(AccentTile),
      ),
      findsNWidgets(9),
    );
    expect(find.byIcon(FlutterRemix.search_line), findsOneWidget);
    expect(find.byIcon(FlutterRemix.book_2_line), findsOneWidget);
    expect(find.byIcon(FlutterRemix.bookmark_3_line), findsOneWidget);
    expect(find.byIcon(FlutterRemix.play_circle_line), findsOneWidget);
    expect(find.byIcon(FlutterRemix.translate), findsOneWidget);
    expect(find.byIcon(FlutterRemix.sun_line), findsOneWidget);
    expect(find.byIcon(FlutterRemix.settings_3_line), findsOneWidget);
    expect(find.byIcon(FlutterRemix.headphone_line), findsOneWidget);
    expect(find.byIcon(FlutterRemix.repeat_2_line), findsOneWidget);

    expect(find.text('Find a verse anywhere in the Mushaf'), findsOneWidget);
    expect(find.text('Jump to a page, surah or verse'), findsOneWidget);
    expect(find.text('Return to a page you saved'), findsOneWidget);
    expect(find.text('Travel the Mushaf at a set pace'), findsOneWidget);
    expect(find.text('Read the meaning alongside the verse'), findsOneWidget);
    expect(find.text('Invert the page for low light'), findsOneWidget);
    expect(find.text('All display preferences'), findsOneWidget);
    expect(find.text('Reciters and downloaded recitation'), findsOneWidget);
    expect(find.text('Start or end a Subac session'), findsOneWidget);
  });

  // ---- placement ----------------------------------------------------------

  testWidgets('meets the bottom edge and spans the full width', (tester) async {
    await pumpBar(tester);
    final screen = tester.getRect(find.byType(MaterialApp));
    final bar = tester.getRect(find.byType(AppBar));

    await openMenu(tester);
    final sheet = tester.getRect(sheetSurfaceFinder());

    expect(
      sheet.bottom,
      closeTo(screen.bottom, 1),
      reason: 'a menu that does not reach the bottom edge is a floating card',
    );
    expect(sheet.width, closeTo(screen.width, 1));
    expect(
      sheet.center.dy,
      greaterThan(screen.center.dy),
      reason: 'the menu belongs in the lower half, under the thumb',
    );
    expect(
      sheet.top,
      greaterThan(bar.bottom),
      reason: 'the menu must not cover the bar it was opened from',
    );
  });

  testWidgets('rows clear the 48dp minimum tap target', (tester) async {
    await pumpBar(tester);
    await openMenu(tester);
    final sheetWidth = tester.getRect(sheetSurfaceFinder()).width;

    for (final label in [
      'Search',
      'Go To Page',
      'Bookmarks',
      'Auto Scroll',
      'Translation',
      'Dark Mode',
      'Settings',
      'Audio',
      'Memorize',
    ]) {
      final row = tester.getRect(rowFor(label));
      expect(
        row.height,
        greaterThanOrEqualTo(48),
        reason: '"$label" is under the minimum tap target',
      );
      // Full-width ink: the whole strip is tappable, not just the label.
      expect(row.width, closeTo(sheetWidth, 2));
    }
  });

  // ---- surface ------------------------------------------------------------

  // One pump per brightness: re-pumping a second MaterialApp while a sheet is
  // still open leaves the first route's scrim over the ⋮ button.
  for (final (name, brightness, theme) in [
    ('light', Brightness.light, AppTheme.light),
    ('dark', Brightness.dark, AppTheme.dark),
  ]) {
    testWidgets('takes its $name surface from the theme', (tester) async {
      await pumpBar(tester, brightness: brightness);
      await openMenu(tester);

      expect(
        tester.widget<Material>(sheetSurfaceFinder()).color,
        theme.bottomSheetTheme.modalBackgroundColor,
      );
    });
  }

  test('the two themes give the menu different surfaces', () {
    expect(
      AppTheme.dark.bottomSheetTheme.modalBackgroundColor,
      isNot(AppTheme.light.bottomSheetTheme.modalBackgroundColor),
    );
  });

  // ---- toggles ------------------------------------------------------------

  testWidgets('Dark Mode shows its state and closes the menu', (tester) async {
    final selected = await pumpBar(tester);
    await openMenu(tester);

    // The state is visible before it is touched, which a plain row could not
    // show at all. Auto Scroll and Translation carry switches of their own
    // above this one, so Dark Mode's is addressed by its row, not by ordinal.
    await tester.ensureVisible(find.text('Dark Mode'));
    await tester.pumpAndSettle();
    expect(tester.widget<Switch>(switchFor('Dark Mode')).value, isFalse);

    await tester.tap(find.text('Dark Mode'));
    await tester.pumpAndSettle();

    expect(selected, [ReaderMenuAction.darkMode]);
    expect(
      find.text('Dark Mode'),
      findsNothing,
      reason: 'every row closes the menu, toggles included',
    );
  });

  testWidgets('the switch takes the same path as the row', (tester) async {
    final selected = await pumpBar(tester);
    await openMenu(tester);

    await tester.ensureVisible(switchFor('Dark Mode'));
    await tester.pumpAndSettle();
    await tester.tap(switchFor('Dark Mode'));
    await tester.pumpAndSettle();

    expect(selected, [ReaderMenuAction.darkMode]);
  });

  // ---- dismissal ----------------------------------------------------------

  testWidgets('an outside tap closes the menu and nothing else', (
    tester,
  ) async {
    final selected = await pumpBar(tester);
    await openMenu(tester);
    expect(find.text('Search'), findsOneWidget);

    // Above the sheet, on the scrim.
    await tester.tapAt(const Offset(195, 120));
    await tester.pumpAndSettle();

    expect(find.text('Search'), findsNothing);
    expect(selected, isEmpty, reason: 'no action should fire');
    expect(find.text('mushaf page'), findsOneWidget);
  });
}
