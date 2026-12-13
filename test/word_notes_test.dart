// The word-note feature's presentation pieces: the input dialog's contract
// (character cap, Save / Cancel / Delete) and the overlay that marks a noted
// word and shows its note in a popup above it.
//
// The full path — hold a word, tap Note, see it appear — needs a real Mushaf
// renderer behind MushafPageStore, which `flutter test` has no app-support
// directory for; the storage layer is covered in word_note_repository_test and
// the wiring in AyahHighlightLayer is thin. These cover the visible behaviour.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_app/core/theme/app_theme.dart';
import 'package:quran_app/features/notes/domain/word_note.dart';
import 'package:quran_app/features/notes/presentation/widgets/word_note_dialog.dart';
import 'package:quran_app/features/notes/presentation/widgets/word_notes_layer.dart';
import 'package:quran_app/features/quran/domain/page_layout.dart';

void main() {
  group('WordNoteDialog', () {
    Future<WordNoteDialogResult?> openDialog(
      WidgetTester tester, {
      String? existingText,
      String? word,
    }) async {
      WordNoteDialogResult? result;
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: Builder(
            builder: (context) => Scaffold(
              body: Center(
                child: ElevatedButton(
                  onPressed: () async {
                    result = await WordNoteDialog.show(
                      context,
                      existingText: existingText,
                      word: word,
                    );
                  },
                  child: const Text('open'),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      return result;
    }

    testWidgets('enforces the character cap in the field itself', (
      tester,
    ) async {
      await openDialog(tester);

      final tooLong = 'x' * (WordNote.maxLength + 12);
      await tester.enterText(find.byKey(WordNoteDialog.fieldKey), tooLong);
      await tester.pump();

      final field = tester.widget<TextField>(
        find.byKey(WordNoteDialog.fieldKey),
      );
      expect(field.controller!.text.length, WordNote.maxLength);
    });

    testWidgets('Cancel closes with no result', (tester) async {
      await openDialog(tester);
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(find.byType(WordNoteDialog), findsNothing);
    });

    testWidgets('Save returns the trimmed text', (tester) async {
      WordNoteDialogResult? captured;
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: Builder(
            builder: (context) => Scaffold(
              body: Center(
                child: ElevatedButton(
                  onPressed: () async {
                    captured = await WordNoteDialog.show(context);
                  },
                  child: const Text('open'),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byKey(WordNoteDialog.fieldKey),
        '  be grateful  ',
      );
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();

      expect(captured, isNotNull);
      expect(captured!.isDelete, isFalse);
      expect(captured!.text, 'be grateful');
    });

    testWidgets('Delete appears only when editing an existing note', (
      tester,
    ) async {
      await openDialog(tester);
      expect(find.text('Delete'), findsNothing);
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();

      await openDialog(tester, existingText: 'old note');
      expect(find.text('Delete'), findsOneWidget);
      final field = tester.widget<TextField>(
        find.byKey(WordNoteDialog.fieldKey),
      );
      expect(field.controller!.text, 'old note');
    });

    testWidgets('shows the held word above the field, only when given', (
      tester,
    ) async {
      await openDialog(tester);
      expect(find.byKey(WordNoteDialog.wordKey), findsNothing);
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();

      await openDialog(tester, word: 'ٱلرَّحۡمَٰنِ');
      expect(find.byKey(WordNoteDialog.wordKey), findsOneWidget);
      expect(find.text('ٱلرَّحۡمَٰنِ'), findsOneWidget);
    });
  });

  group('WordNotesLayer', () {
    // Two Mushaf lines in a 400x600 page: line 1 at y 40-70 (too near the top
    // for a popup above it), line 2 at y 200-230. The page is centred in the
    // 800x600 test screen, so it sits at x 200..600.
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
          line: 2,
          surah: 1,
          ayah: 2,
          word: 1,
          minX: 180,
          maxX: 240,
          minY: 200,
          maxY: 230,
        ),
        // Another word of the same ayah, which must stay unmarked.
        box(
          line: 2,
          surah: 1,
          ayah: 2,
          word: 2,
          minX: 100,
          maxX: 170,
          minY: 200,
          maxY: 230,
        ),
      ],
    );

    Widget host(
      List<WordNote> notes, {
      ValueChanged<WordBbox>? onEditNote,
      PageLayout? pageLayout,
      Size size = const Size(400, 600),
    }) => MaterialApp(
      theme: AppTheme.light,
      home: Scaffold(
        body: Center(
          child: SizedBox.fromSize(
            size: size,
            child: Stack(
              children: [
                WordNotesLayer(
                  notes: notes,
                  layout: pageLayout ?? layout,
                  renderedSize: size,
                  onEditNote: onEditNote,
                ),
              ],
            ),
          ),
        ),
      ),
    );

    WordNote note(String text, {int ayah = 2, int word = 1}) => WordNote(
      surahNumber: 1,
      ayahNumber: ayah,
      wordIndex: word,
      pageNumber: 1,
      text: text,
      createdAt: DateTime(2026),
      updatedAt: DateTime(2026),
    );

    Finder washes() => find.descendant(
      of: find.byType(WordNotesLayer),
      matching: find.byType(DecoratedBox),
    );
    final popup = find.byKey(WordNotesLayer.popupKey);

    // Word 1 of ayah 2, in screen coordinates.
    const word = Rect.fromLTRB(380, 200, 440, 230);

    testWidgets('nothing renders with no notes', (tester) async {
      await tester.pumpWidget(host(const []));
      expect(find.byType(Text), findsNothing);
      expect(washes(), findsNothing);
    });

    testWidgets('only the noted word is marked, and its text is not drawn '
        'on the page', (tester) async {
      await tester.pumpWidget(host([note('mercy, not anger')]));

      expect(find.text('mercy, not anger'), findsNothing);
      expect(popup, findsNothing);

      // One wash, over that one word (plus a small bleed for its marks) —
      // not its ayah's other word, not its line.
      expect(washes(), findsOneWidget);
      final wash = tester.getRect(washes());
      expect(wash.center.dx, closeTo(word.center.dx, 0.01));
      expect(wash.center.dy, closeTo(word.center.dy, 0.01));
      expect(wash.width, lessThan(word.width + 8));
      expect(wash.height, lessThan(word.height + 8));
      expect(wash.contains(word.topLeft), isTrue);
      expect(wash.contains(word.bottomRight - const Offset(0.1, 0.1)), isTrue);
    });

    testWidgets('tapping the word shows its note directly above it', (
      tester,
    ) async {
      await tester.pumpWidget(host([note('mercy, not anger')]));
      await tester.tapAt(word.center);
      await tester.pumpAndSettle();

      expect(popup, findsOneWidget);
      expect(
        find.descendant(of: popup, matching: find.text('mercy, not anger')),
        findsOneWidget,
      );
      final rect = tester.getRect(popup);
      expect(rect.bottom, lessThanOrEqualTo(word.top));
      expect(rect.bottom, greaterThan(word.top - 20));
      expect(rect.center.dx, closeTo(word.center.dx, 0.5));
    });

    testWidgets('a word too near the top gets its popup below it', (
      tester,
    ) async {
      await tester.pumpWidget(host([note('top line', ayah: 1)]));
      // Word 1 of ayah 1: x 500..560, y 40..70 on screen.
      await tester.tapAt(const Offset(530, 55));
      await tester.pumpAndSettle();

      final rect = tester.getRect(popup);
      expect(rect.top, greaterThanOrEqualTo(70));
      expect(rect.top, lessThan(90));
    });

    testWidgets('a word at the screen edge keeps its popup on screen', (
      tester,
    ) async {
      final edge = PageLayout(
        pageNumber: 1,
        width: 800,
        height: 600,
        wordBboxes: [
          box(
            line: 2,
            surah: 1,
            ayah: 2,
            word: 1,
            minX: 780,
            maxX: 798,
            minY: 300,
            maxY: 330,
          ),
        ],
      );
      await tester.pumpWidget(
        host(
          [note('a fairly long note')],
          pageLayout: edge,
          size: const Size(800, 600),
        ),
      );
      await tester.tapAt(const Offset(789, 315));
      await tester.pumpAndSettle();

      final rect = tester.getRect(popup);
      expect(rect.right, lessThanOrEqualTo(800));
      expect(rect.left, greaterThanOrEqualTo(0));
      expect(rect.bottom, lessThanOrEqualTo(300));
    });

    testWidgets('the popup closes on its own after 10 seconds; the mark '
        'stays and a tap brings the note back', (tester) async {
      await tester.pumpWidget(host([note('grateful')]));
      await tester.tapAt(word.center);
      await tester.pumpAndSettle();
      expect(popup, findsOneWidget);

      await tester.pump(const Duration(seconds: 9));
      expect(popup, findsOneWidget);

      await tester.pump(const Duration(seconds: 1));
      await tester.pumpAndSettle();
      expect(popup, findsNothing);
      expect(washes(), findsOneWidget);

      await tester.tapAt(word.center);
      await tester.pumpAndSettle();
      expect(find.text('grateful'), findsOneWidget);
    });

    testWidgets('reopening restarts the 10 second countdown', (tester) async {
      await tester.pumpWidget(host([note('grateful')]));
      await tester.tapAt(word.center);
      await tester.pumpAndSettle();
      await tester.pump(const Duration(seconds: 8));

      await tester.tapAt(word.center);
      await tester.pumpAndSettle();
      await tester.pump(const Duration(seconds: 8));
      expect(popup, findsOneWidget);

      await tester.pump(const Duration(seconds: 2));
      expect(popup, findsNothing);
    });

    testWidgets('a touch anywhere else closes the popup at once, keeping '
        'the mark', (tester) async {
      await tester.pumpWidget(host([note('grateful')]));
      await tester.tapAt(word.center);
      await tester.pumpAndSettle();
      expect(popup, findsOneWidget);

      await tester.tapAt(const Offset(20, 580));
      await tester.pump();
      expect(popup, findsNothing);
      expect(washes(), findsOneWidget);
    });

    testWidgets('tapping the popup hands its word over for editing', (
      tester,
    ) async {
      WordBbox? edited;
      await tester.pumpWidget(
        host([note('grateful')], onEditNote: (box) => edited = box),
      );
      await tester.tapAt(word.center);
      await tester.pumpAndSettle();

      await tester.tap(popup);
      await tester.pumpAndSettle();

      expect(edited, isNotNull);
      expect(edited!.suraNumber, 1);
      expect(edited!.ayahNumber, 2);
      expect(edited!.wordPosition, 1);
      expect(popup, findsNothing);
    });

    testWidgets('an edited note shows its new text; a deleted one loses its '
        'mark and popup', (tester) async {
      await tester.pumpWidget(host([note('old')]));
      await tester.tapAt(word.center);
      await tester.pumpAndSettle();

      await tester.pumpWidget(host([note('new')]));
      await tester.pumpAndSettle();
      expect(find.text('new'), findsOneWidget);
      expect(find.text('old'), findsNothing);

      await tester.pumpWidget(host(const []));
      await tester.pumpAndSettle();
      expect(popup, findsNothing);
      expect(washes(), findsNothing);
    });

    testWidgets('a note whose word is not on the page is skipped', (
      tester,
    ) async {
      final orphan = WordNote(
        surahNumber: 9,
        ayahNumber: 9,
        wordIndex: 9,
        pageNumber: 1,
        text: 'no anchor',
        createdAt: DateTime(2026),
        updatedAt: DateTime(2026),
      );
      await tester.pumpWidget(host([orphan]));
      expect(washes(), findsNothing);
    });
  });

  group('noted words and the edge page-turn strips', () {
    // An 800x600 screen showing one 800x600 page of a two-page PageView, with
    // the reader's 72 px tap strips lying over both edges. Noted words sit
    // inside the left strip, inside the right strip, and in the middle.
    const strip = 72.0;
    const left = Rect.fromLTRB(10, 280, 60, 310);
    const right = Rect.fromLTRB(740, 280, 790, 310);
    const middle = Rect.fromLTRB(380, 280, 440, 310);

    WordBbox at(Rect r, int word) => WordBbox(
      lineNumber: 1,
      suraNumber: 1,
      ayahNumber: 1,
      wordPosition: word,
      minX: r.left.toInt(),
      maxX: r.right.toInt(),
      minY: r.top.toInt(),
      maxY: r.bottom.toInt(),
    );

    final layout = PageLayout(
      pageNumber: 1,
      width: 800,
      height: 600,
      wordBboxes: [at(left, 1), at(right, 2), at(middle, 3)],
    );

    WordNote note(int word) => WordNote(
      surahNumber: 1,
      ayahNumber: 1,
      wordIndex: word,
      pageNumber: 1,
      text: 'note $word',
      createdAt: DateTime(2026),
      updatedAt: DateTime(2026),
    );

    late PageController pages;
    late List<String> turns;

    Future<void> pump(WidgetTester tester) async {
      tester.view.physicalSize = const Size(800, 600);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      pages = PageController();
      addTearDown(pages.dispose);
      turns = [];
      Widget edge(Alignment alignment, String name) => Align(
        alignment: alignment,
        child: YieldToNotedWords(
          child: GestureDetector(
            behavior: HitTestBehavior.translucent,
            onTap: () => turns.add(name),
            child: const SizedBox(width: strip, height: double.infinity),
          ),
        ),
      );
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: Scaffold(
            body: Stack(
              children: [
                PageView(
                  controller: pages,
                  children: [
                    Stack(
                      children: [
                        WordNotesLayer(
                          notes: [note(1), note(2), note(3)],
                          layout: layout,
                          renderedSize: const Size(800, 600),
                        ),
                      ],
                    ),
                    const SizedBox.expand(),
                  ],
                ),
                edge(Alignment.centerLeft, 'previous'),
                edge(Alignment.centerRight, 'next'),
              ],
            ),
          ),
        ),
      );
    }

    final popup = find.byKey(WordNotesLayer.popupKey);

    for (final (name, rect, word) in [
      ('left edge', left, 1),
      ('right edge', right, 2),
      ('middle', middle, 3),
    ]) {
      testWidgets('a tap on a noted word at the $name opens its note and '
          'turns no page', (tester) async {
        await pump(tester);
        await tester.tapAt(rect.center);
        await tester.pumpAndSettle();

        expect(
          find.descendant(of: popup, matching: find.text('note $word')),
          findsOneWidget,
        );
        expect(turns, isEmpty);
        expect(pages.page, 0);
      });
    }

    testWidgets('the strips still turn the page off a noted word', (
      tester,
    ) async {
      await pump(tester);
      await tester.tapAt(const Offset(30, 100));
      await tester.tapAt(const Offset(770, 500));
      await tester.pumpAndSettle();

      expect(turns, ['previous', 'next']);
      expect(popup, findsNothing);
    });

    testWidgets('a swipe begun on a noted word turns no page', (tester) async {
      await pump(tester);
      await tester.dragFrom(right.center, const Offset(-500, 0));
      await tester.pumpAndSettle();
      expect(pages.page, 0);

      // The same swipe begun off the word turns it as ever.
      await tester.dragFrom(const Offset(600, 100), const Offset(-500, 0));
      await tester.pumpAndSettle();
      expect(pages.page, 1);
    });
  });
}
