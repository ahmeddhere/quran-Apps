import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_app/core/widgets/draggable_player.dart';
import 'package:quran_app/features/quran/presentation/widgets/quran_search_results.dart';

/// A 400×800 screen with one player resting 100 from the bottom, kept 80
/// clear of the top.
Widget _screen({required VoidCallback onPlay, String key = 'test'}) =>
    MaterialApp(
      home: Scaffold(
        body: Stack(
          children: [
            Positioned.fill(
              child: DraggablePlayer(
                positionKey: key,
                restBottom: 100,
                minTop: 80,
                child: SizedBox(
                  key: const Key('player'),
                  width: 400,
                  height: 90,
                  child: Material(
                    child: Center(
                      child: IconButton(
                        key: const Key('play'),
                        icon: const Icon(Icons.play_arrow),
                        onPressed: onPlay,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );

void main() {
  setUp(DraggablePlayer.resetPositions);

  Future<void> setSize(WidgetTester tester) async {
    tester.view.physicalSize = const Size(400, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
  }

  testWidgets('a tap still reaches the player buttons', (tester) async {
    await setSize(tester);
    var plays = 0;
    await tester.pumpWidget(_screen(onPlay: () => plays++));
    await tester.tap(find.byKey(const Key('play')));
    expect(plays, 1);
  });

  testWidgets('drags up, never above minTop or below its rest', (tester) async {
    await setSize(tester);
    await tester.pumpWidget(_screen(onPlay: () {}));
    final player = find.byKey(const Key('player'));
    final restTop = tester.getTopLeft(player).dy;
    expect(restTop, 800 - 100 - 90);

    await tester.drag(player, const Offset(0, -200));
    await tester.pump();
    expect(tester.getTopLeft(player).dy, closeTo(restTop - 200, 1));

    // Far past the top: stops at minTop.
    await tester.drag(player, const Offset(0, -2000));
    await tester.pump();
    expect(tester.getTopLeft(player).dy, closeTo(80, 1));

    // Far past the bottom: stops at its rest, clear of the nav.
    await tester.drag(player, const Offset(0, 2000));
    await tester.pump();
    expect(tester.getTopLeft(player).dy, closeTo(restTop, 1));
  });

  testWidgets('keeps its spot when the screen is built again', (tester) async {
    await setSize(tester);
    await tester.pumpWidget(_screen(onPlay: () {}));
    final player = find.byKey(const Key('player'));
    final restTop = tester.getTopLeft(player).dy;
    await tester.drag(player, const Offset(0, -150));
    await tester.pump();

    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(_screen(onPlay: () {}));
    await tester.pump();
    expect(tester.getTopLeft(player).dy, closeTo(restTop - 150, 1));
  });

  group('QuranPageJumpResult.pageIn', () {
    test('reads Western and Arabic-Indic digits', () {
      expect(QuranPageJumpResult.pageIn('45'), 45);
      expect(QuranPageJumpResult.pageIn(' 604 '), 604);
      expect(QuranPageJumpResult.pageIn('٦٠٤'), 604);
      expect(QuranPageJumpResult.pageIn('۱۲'), 12);
    });

    test('is null for any other search', () {
      expect(QuranPageJumpResult.pageIn(''), isNull);
      expect(QuranPageJumpResult.pageIn('الرحمن'), isNull);
      expect(QuranPageJumpResult.pageIn('2:255'), isNull);
      expect(QuranPageJumpResult.pageIn('12345'), isNull);
    });

    test('reads out-of-range numbers, for the range message', () {
      expect(QuranPageJumpResult.pageIn('0'), 0);
      expect(QuranPageJumpResult.pageIn('605'), 605);
    });
  });
}
