// MushafPagePosition.requestReveal — the hook the reader uses on a rotation to
// scroll a page to the verse currently being recited.
//
// In landscape the page is fit to the window's width and is taller than the
// short viewport, so there is real vertical travel: the request resolves into
// a concrete MushafPagePosition.progress once MushafPageSurface knows its
// metrics. In portrait the whole page is on screen with nothing to scroll, so
// the request simply drops itself rather than lingering to fire stale later.

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_app/features/quran/presentation/widgets/mushaf_page_surface.dart';

void main() {
  // Page width / height for the scan. Taller than it is wide, like a Mushaf
  // leaf.
  const aspectRatio = 0.7;

  Future<void> pumpSurface(
    WidgetTester tester, {
    required Size window,
    required MushafPagePosition position,
  }) async {
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.rtl,
        child: Align(
          alignment: Alignment.topLeft,
          child: SizedBox(
            width: window.width,
            height: window.height,
            child: MushafPageSurface(
              position: position,
              zoom: ValueNotifier<double?>(null),
              aspectRatio: aspectRatio,
              child: const SizedBox.expand(),
            ),
          ),
        ),
      ),
    );
  }

  double translateY(WidgetTester tester) => tester
      .widget<Transform>(
        find.descendant(
          of: find.byType(MushafPageSurface),
          matching: find.byType(Transform),
        ),
      )
      .transform
      .getTranslation()
      .y;

  testWidgets(
    'a page taller than the window scrolls to the requested verse fraction',
    (tester) async {
      final position = MushafPagePosition();
      // Window far shorter than the page: 300 wide fits the page to 300 /
      // 0.7 ≈ 428 tall, well past the 150-tall viewport.
      const window = Size(300, 150);
      await pumpSurface(tester, window: window, position: position);

      expect(position.progress, 0);
      expect(position.pendingRevealFraction, isNull);

      position.requestReveal(0.4);
      expect(position.pendingRevealFraction, 0.4);
      await tester.pump();

      // Consumed and resolved into a concrete offset, not left dangling.
      expect(position.pendingRevealFraction, isNull);
      expect(position.progress, greaterThan(0.4));
      expect(position.progress, lessThan(0.8));

      // The point 0.4 of the way down the page now sits ~8% of the window's
      // height below its top — the reveal inset.
      const contentHeight = 300 / aspectRatio;
      final screenYOfFraction = translateY(tester) + 0.4 * contentHeight;
      expect(
        screenYOfFraction,
        moreOrLessEquals(0.08 * window.height, epsilon: 2),
      );
    },
  );

  testWidgets('an animated request glides to the verse instead of jumping', (
    tester,
  ) async {
    final position = MushafPagePosition();
    const window = Size(300, 150);
    await pumpSurface(tester, window: window, position: position);

    position.requestReveal(0.6, animate: true);
    await tester.pump(); // request consumed, glide scheduled for next frame
    expect(position.pendingRevealFraction, isNull);

    await tester.pump(); // post-frame fires, glide starts
    await tester.pump(const Duration(milliseconds: 80));
    final midway = position.progress;
    expect(midway, greaterThan(0));
    expect(midway, lessThan(0.6), reason: 'still gliding, not there yet');

    await tester.pumpAndSettle();
    expect(position.progress, greaterThan(0.4));
    expect(position.progress, lessThan(0.9));
  });

  testWidgets(
    'a request is dropped, not stored, when the page fits the window',
    (tester) async {
      final position = MushafPagePosition();
      // 300 wide, 600 tall: the page is only ~428 tall, so it fits whole and
      // there is no vertical travel to reveal anything against.
      await pumpSurface(
        tester,
        window: const Size(300, 600),
        position: position,
      );

      position.requestReveal(0.4);
      await tester.pump();

      expect(
        position.pendingRevealFraction,
        isNull,
        reason: 'nothing to scroll — the request must not linger',
      );
      expect(position.progress, 0);
    },
  );

  testWidgets('a deliberate move supersedes an unresolved reveal request', (
    tester,
  ) async {
    final position = MushafPagePosition();
    await pumpSurface(tester, window: const Size(300, 150), position: position);

    position.requestReveal(0.9);
    position.progress = 0.1; // the reader drags before the reveal resolves
    expect(position.pendingRevealFraction, isNull);

    await tester.pump();
    expect(position.progress, moreOrLessEquals(0.1, epsilon: 0.001));
  });
}
