// The binding rule ruled down the spine edge of every Mushaf leaf: a filled
// bar on the right page of a facing pair and a single line on the left page,
// swapping edges with the page's parity the way a printed spread does.
//
// The geometry is asserted directly through `MushafBindingRules.ruleFor`
// rather than through a golden: a single filled rect is exactly the kind of
// thing a golden records faithfully and tells you nothing about, and the
// property that matters here — which edge carries which treatment — is not
// visual at all.

import 'dart:ui' show Rect, Size;

import 'package:flutter_test/flutter_test.dart';
import 'package:quran_app/features/quran/presentation/widgets/mushaf_binding_rules.dart';

void main() {
  /// A handset-sized reader frame with the margin it would compute there.
  const size = Size(400, 800);
  const labelInset = 20.0;

  Rect ruleOn(
    int pageNumber, {
    Size size = size,
    double labelInset = labelInset,
    double bottomInset = 0,
  }) => MushafBindingRules.ruleFor(
    size: size,
    pageNumber: pageNumber,
    labelInset: labelInset,
    bottomInset: bottomInset,
  );

  // ---- which edge carries which treatment ----------------------------------

  test('an odd page is a right page: a filled bar on its left edge', () {
    final rule = ruleOn(101);
    final centre = size.width / 2;

    expect(rule.left, lessThan(centre), reason: 'bar on the left edge');
    expect(
      rule.width,
      greaterThan(2),
      reason: 'the right page carries the thicker, filled treatment',
    );
  });

  test('an even page is a left page: a thin line on its right edge', () {
    final rule = ruleOn(100);
    final centre = size.width / 2;

    expect(rule.right, greaterThan(centre), reason: 'line on the right edge');
    expect(
      rule.width,
      lessThan(2),
      reason: 'the left page carries the thinner, single-line treatment',
    );
  });

  test('facing pages sit the same distance from the shared gutter', () {
    // 100 and 101 face each other in the spread. They carry different
    // treatments by design (line vs. bar), but both start growing inward
    // from the same distance off their spine-facing screen edge.
    final left = ruleOn(100); // line grows in from the right edge
    final right = ruleOn(101); // bar grows in from the left edge

    expect(right.left, closeTo(size.width - left.right, 0.0001));
  });

  test('the parity holds at both ends of the Mushaf', () {
    for (final page in [1, 2, 603, 604]) {
      final rule = ruleOn(page);
      expect(
        rule.left < size.width / 2,
        page.isOdd,
        reason: 'page $page is ruled on the wrong side',
      );
    }
  });

  // ---- weight ---------------------------------------------------------------

  test('the right page bar is thicker than the left page line', () {
    final bar = ruleOn(7); // odd -> right page
    final line = ruleOn(8); // even -> left page

    expect(
      bar.width,
      greaterThan(line.width),
      reason: 'the filled bar must read as heavier than the single line',
    );
  });

  test('the left page line stays a hairline', () {
    for (final page in [8, 100, 604]) {
      expect(ruleOn(page).width, lessThanOrEqualTo(1.5), reason: 'page $page');
    }
  });

  // ---- placement in the margin ----------------------------------------------

  test('the rule sits in the margin, never in the text block', () {
    // Every margin the reader can compute: the clamped floor, a handset, and
    // the clamped ceiling on a tablet.
    for (final inset in [12.0, 20.0, 40.0]) {
      for (final page in [55, 56]) {
        final rule = ruleOn(page, labelInset: inset);
        final fromEdge = rule.left < size.width / 2
            ? rule.right
            : size.width - rule.left;
        expect(
          fromEdge,
          lessThan(inset),
          reason: 'the rule crosses the $inset text margin on page $page',
        );
        expect(
          rule.left,
          greaterThan(0),
          reason: 'the rule runs off the edge at inset $inset',
        );
      }
    }
  });

  test('the rule stops short of the trim at both ends', () {
    final rule = ruleOn(9);
    expect(rule.top, greaterThan(0));
    expect(rule.bottom, lessThan(size.height));
  });

  test('the rule clears the system gesture bar', () {
    const gestureBar = 48.0;
    final rule = ruleOn(9, bottomInset: gestureBar);
    expect(rule.bottom, lessThanOrEqualTo(size.height - gestureBar));
  });

  test('the rule runs nearly the full height of the page', () {
    final rule = ruleOn(9);
    expect(rule.height, greaterThan(size.height * 0.9));
  });

  test(
    'a viewport too short for its margins collapses instead of inverting',
    () {
      // A rect with a negative height would be dropped silently by the canvas
      // and show up as a rule that vanishes on a keyboard-shrunk frame.
      final rule = ruleOn(9, size: const Size(400, 10), bottomInset: 48);
      expect(rule.height, greaterThanOrEqualTo(0));
    },
  );
}
