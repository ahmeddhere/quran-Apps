// The interlinear word-note feature's presentation pieces: the input dialog's
// contract (character cap, Save / Cancel / Delete) and the overlay that draws
// a saved note in the gap above its word.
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
  });

  group('WordNotesLayer', () {
    // Two Mushaf lines, 100px apart in a 400x600 page: line 1 at y 40-70,
    // line 2 at y 200-230. A one-word ayah sits on line 2.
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
      ],
    );

    Widget host(List<WordNote> notes) => MaterialApp(
      theme: AppTheme.light,
      home: Scaffold(
        body: Center(
          child: SizedBox(
            width: 400,
            height: 600,
            child: Stack(
              children: [
                WordNotesLayer(
                  notes: notes,
                  layout: layout,
                  renderedSize: const Size(400, 600),
                ),
              ],
            ),
          ),
        ),
      ),
    );

    WordNote note(String text, int word) => WordNote(
      surahNumber: 1,
      ayahNumber: word == 1 ? 2 : 1,
      wordIndex: word,
      pageNumber: 1,
      text: text,
      createdAt: DateTime(2026),
      updatedAt: DateTime(2026),
    );

    testWidgets('nothing renders with no notes', (tester) async {
      await tester.pumpWidget(host(const []));
      expect(find.byType(Text), findsNothing);
    });

    testWidgets('a note renders in the gap above its word', (tester) async {
      await tester.pumpWidget(host([note('mercy, not anger', 1)]));

      final label = find.text('mercy, not anger');
      expect(label, findsOneWidget);

      // Between the line above (ends y≈70) and the word it belongs to
      // (starts y≈200), scaled 1:1 here.
      final y = tester.getTopLeft(label).dy;
      expect(y, greaterThan(70));
      expect(y, lessThan(200));
    });

    testWidgets('text size follows the smaller axis when the page is '
        'stretched', (tester) async {
      // A render box taller in proportion than the page (scaleY 1.125 vs
      // scaleX 0.5) — as happens for a page whose native ratio is not the
      // book's shared narrowest. The note must size off the smaller axis, so
      // it reads the same weight rather than ballooning vertically.
      Widget stretchedHost(Size rendered) => MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: Center(
            child: SizedBox.fromSize(
              size: rendered,
              child: Stack(
                children: [
                  WordNotesLayer(
                    notes: [note('grateful', 1)],
                    layout: layout,
                    renderedSize: rendered,
                  ),
                ],
              ),
            ),
          ),
        ),
      );

      await tester.pumpWidget(stretchedHost(const Size(200, 675)));
      final style = tester.widget<Text>(find.text('grateful')).style!;
      // line-height 30 * min(0.5, 1.125) * 0.6 = 9, not 30 * 1.125 * 0.6.
      expect(style.fontSize, closeTo(9, 0.01));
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
      expect(find.text('no anchor'), findsNothing);
    });
  });
}
