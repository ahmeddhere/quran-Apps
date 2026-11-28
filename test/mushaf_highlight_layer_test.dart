// MushafHighlightLayer is the one class that washes ayahs on a rendered Mushaf
// page — the reader's paginated and continuous views both go through it, and
// anything else that shows a page can too. It resolves each AyahHighlight to a
// colour + shape (per-word boxes, or one strip per line) and paints them all in
// a single AyahHighlightPainter, stacked by AyahHighlightStyle.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_app/core/theme/app_theme.dart';
import 'package:quran_app/core/theme/mushaf_colors.dart';
import 'package:quran_app/features/quran/domain/page_layout.dart';
import 'package:quran_app/features/quran/presentation/highlight/ayah_highlight.dart';
import 'package:quran_app/features/quran/presentation/highlight/ayah_highlight_painter.dart';
import 'package:quran_app/features/quran/presentation/highlight/mushaf_highlight_layer.dart';

void main() {
  // A 400x600 page: three words of 1:1 on one line, two words of 1:2 on the
  // next, and 1:3 off on a third line. 2:1 is not on this page at all.
  WordBbox box({
    required int line,
    required int surah,
    required int ayah,
    required int word,
    required int minX,
    required int maxX,
    required int minY,
    required int maxY,
  }) => WordBbox(
    lineNumber: line,
    suraNumber: surah,
    ayahNumber: ayah,
    wordPosition: word,
    minX: minX,
    maxX: maxX,
    minY: minY,
    maxY: maxY,
  );

  const pageSize = Size(400, 600);
  final layout = PageLayout(
    pageNumber: 1,
    width: 400,
    height: 600,
    wordBboxes: [
      box(
        line: 1,
        surah: 1,
        ayah: 1,
        word: 1,
        minX: 300,
        maxX: 360,
        minY: 40,
        maxY: 70,
      ),
      box(
        line: 1,
        surah: 1,
        ayah: 1,
        word: 2,
        minX: 220,
        maxX: 290,
        minY: 40,
        maxY: 70,
      ),
      box(
        line: 1,
        surah: 1,
        ayah: 1,
        word: 3,
        minX: 140,
        maxX: 210,
        minY: 42,
        maxY: 72,
      ),
      box(
        line: 2,
        surah: 1,
        ayah: 2,
        word: 1,
        minX: 300,
        maxX: 360,
        minY: 200,
        maxY: 230,
      ),
      box(
        line: 2,
        surah: 1,
        ayah: 2,
        word: 2,
        minX: 220,
        maxX: 290,
        minY: 200,
        maxY: 230,
      ),
      box(
        line: 3,
        surah: 1,
        ayah: 3,
        word: 1,
        minX: 300,
        maxX: 360,
        minY: 360,
        maxY: 390,
      ),
    ],
  );

  Future<AyahHighlightPainter?> pumpLayer(
    WidgetTester tester,
    List<AyahHighlight> highlights,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: Center(
            child: SizedBox(
              width: pageSize.width,
              height: pageSize.height,
              child: MushafHighlightLayer(
                layout: layout,
                renderedSize: pageSize,
                highlights: highlights,
              ),
            ),
          ),
        ),
      ),
    );
    final painters = tester
        .widgetList<CustomPaint>(find.byType(CustomPaint))
        .map((c) => c.painter)
        .whereType<AyahHighlightPainter>();
    return painters.isEmpty ? null : painters.single;
  }

  testWidgets('no highlights paints nothing', (tester) async {
    expect(await pumpLayer(tester, const []), isNull);
  });

  testWidgets('a highlight for an ayah not on the page is dropped', (
    tester,
  ) async {
    expect(
      await pumpLayer(tester, const [
        AyahHighlight(2, 1, AyahHighlightStyle.playing),
      ]),
      isNull,
    );
  });

  testWidgets('an ayah wash is one continuous strip per line', (tester) async {
    final painter = await pumpLayer(tester, const [
      AyahHighlight(1, 1, AyahHighlightStyle.playing),
    ]);
    expect(painter!.runs, hasLength(1));
    // Three words of 1:1, all on line 1 -> one strip spanning them.
    final rects = painter.runs.single.rects;
    expect(rects, hasLength(1));
    expect(rects.single.left, 140);
    expect(rects.single.right, 360);
  });

  testWidgets('an open note shows only its word, not the rest of its ayah', (
    tester,
  ) async {
    final colors = MushafColors.light;
    final painter = await pumpLayer(tester, const [
      AyahHighlight(1, 1, AyahHighlightStyle.playing),
      AyahHighlight(1, 1, AyahHighlightStyle.noteFocus, word: 2),
    ]);
    expect(painter!.runs, hasLength(1));
    expect(painter.runs.single.color, colors.noteHighlight);
    final rects = painter.runs.single.rects;
    expect(rects, hasLength(1));
    expect(rects.single.left, 220); // word 2 alone
    expect(rects.single.right, 290);
  });

  testWidgets('the tag style merges a line into one strip', (tester) async {
    final painter = await pumpLayer(tester, const [
      AyahHighlight(1, 1, AyahHighlightStyle.tag),
    ]);
    // Three words, all on line 1 -> one merged strip.
    expect(painter!.runs.single.rects, hasLength(1));
  });

  testWidgets('runs are stacked tag-under-playing regardless of input order', (
    tester,
  ) async {
    final colors = MushafColors.light;
    final painter = await pumpLayer(tester, const [
      AyahHighlight(1, 1, AyahHighlightStyle.playing),
      AyahHighlight(1, 2, AyahHighlightStyle.tag),
    ]);
    expect(painter!.runs, hasLength(2));
    expect(painter.runs.first.color, colors.tagHighlight);
    expect(painter.runs.last.color, colors.playingHighlight);
  });

  testWidgets('a held ayah that is also being recited shows one wash', (
    tester,
  ) async {
    final colors = MushafColors.light;
    final painter = await pumpLayer(tester, const [
      AyahHighlight(1, 1, AyahHighlightStyle.selection),
      AyahHighlight(1, 1, AyahHighlightStyle.playing),
    ]);
    expect(painter!.runs, hasLength(1));
    expect(painter.runs.single.color, colors.playingHighlight);
  });

  testWidgets(
    'a tag still shows alongside the word-box wash on the same ayah',
    (tester) async {
      final colors = MushafColors.light;
      final painter = await pumpLayer(tester, const [
        AyahHighlight(1, 1, AyahHighlightStyle.tag),
        AyahHighlight(1, 1, AyahHighlightStyle.playing),
      ]);
      expect(painter!.runs, hasLength(2));
      expect(painter.runs.first.color, colors.tagHighlight);
      expect(painter.runs.last.color, colors.playingHighlight);
    },
  );

  testWidgets('each style resolves to its MushafColors wash', (tester) async {
    final colors = MushafColors.light;
    final painter = await pumpLayer(tester, const [
      AyahHighlight(1, 1, AyahHighlightStyle.selection),
      AyahHighlight(1, 2, AyahHighlightStyle.playing),
      AyahHighlight(1, 3, AyahHighlightStyle.subacUser),
    ]);
    final byColor = {for (final r in painter!.runs) r.color};
    expect(byColor, {
      colors.ayahHighlight,
      colors.playingHighlight,
      colors.subacUserHighlight,
    });
  });
}
