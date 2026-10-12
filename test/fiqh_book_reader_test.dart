// Safinat al-Najaa ships inside the app: its text parses into headed sections
// that match the printed edition's contents, tapping the book on the Level 1
// list opens it, and the contents screen jumps to any heading.

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:quran_app/core/theme/app_theme.dart';
import 'package:quran_app/features/fiqh/data/fiqh_book_texts.dart';
import 'package:quran_app/features/fiqh/domain/fiqh_level.dart';
import 'package:quran_app/features/fiqh/domain/fiqh_text.dart';
import 'package:quran_app/features/fiqh/presentation/fiqh_book_toc_screen.dart';
import 'package:quran_app/features/fiqh/presentation/fiqh_level_screen.dart';
import 'package:quran_app/features/fiqh/presentation/fiqh_text_pages.dart';
import 'package:quran_app/l10n/l10n.dart';
import 'package:quran_app/l10n/somali_fallback_localizations.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

class _TempPaths extends PathProviderPlatform {
  final String dir;
  _TempPaths(this.dir);

  @override
  Future<String?> getApplicationDocumentsPath() async => dir;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    PathProviderPlatform.instance = _TempPaths(
      Directory.systemTemp.createTempSync('fiqh_reader_test').path,
    );
  });

  const safinah = 'سفينة النجاة';

  test('parses headings, quote, basmala, bold runs and footnotes', () {
    final text = FiqhText.parse('''
> «quote»
~ basmala
intro line
## في أولى
**رأس :** نص
### فرعي
^ حاشية
''');

    expect(text.intro.map((b) => b.kind), [
      FiqhBlockKind.quote,
      FiqhBlockKind.basmala,
      FiqhBlockKind.paragraph,
    ]);
    expect(text.sections.map((s) => (s.title, s.isSubheading)), [
      ('في أولى', false),
      ('فرعي', true),
    ]);
    final runs = text.sections.first.blocks.single.runs;
    expect(runs.map((r) => (r.text, r.bold)), [
      ('رأس :', true),
      (' نص', false),
    ]);
    expect(text.sections.last.blocks.single.kind, FiqhBlockKind.footnote);
  });

  test(
    'the bundled Safinat text has every heading of the printed contents',
    () async {
      final db = await openDatabase(
        File('assets/quran_app.db').absolute.path,
        readOnly: true,
        singleInstance: false,
      );
      final rows = await db.query(
        'fiqh_text',
        columns: ['body'],
        where: 'book = ?',
        whereArgs: ['safinat_al_naja'],
      );
      await db.close();
      final text = FiqhText.parse(rows.single['body']! as String);

      // 77 fasl headings plus 6 unlabelled sub-headings in the book's contents.
      expect(text.sections.where((s) => !s.isSubheading), hasLength(77));
      expect(text.sections.where((s) => s.isSubheading), hasLength(6));
      expect(text.sections.first.title, 'في أركان الإسلام');
      expect(text.sections.last.title, 'في استحباب زيارة قبر سيد المرسلين ﷺ');
      for (final section in text.sections) {
        expect(section.blocks, isNotEmpty, reason: section.title);
        for (final block in section.blocks) {
          expect(block.plainText, isNot(contains('**')), reason: section.title);
          expect(block.plainText, isNot(contains('#')), reason: section.title);
        }
      }
    },
  );

  testWidgets('opens on its contents, then one part at a time', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.5;
    addTearDown(tester.view.reset);
    // The asset read needs a real event loop, which a widget test's fake clock
    // never turns; FiqhBookTexts keeps the parse, so the screen finds it ready.
    await tester.runAsync(() => FiqhBookTexts.load(safinah));

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        locale: const Locale('so'),
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: const [
          ...AppLocalizations.localizationsDelegates,
          ...somaliFallbackDelegates,
        ],
        home: FiqhLevelScreen(
          level: FiqhLevel.all.first,
          onSwitchDestination: (_) {},
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text(safinah));
    await tester.pumpAndSettle();

    // The book opens on its contents, not its text.
    expect(find.text('المقدمة'), findsNothing);
    expect(find.textContaining('/ '), findsNothing);
    expect(find.text('فصل: في أركان الإسلام'), findsOneWidget);
    expect(find.text('في أركان الإسلام'), findsNothing);

    // A heading opens that part alone.
    final target = find.text('فصل: في أحكام الماء');
    await tester.scrollUntilVisible(target, 100);
    await tester.tap(target);
    await tester.pumpAndSettle();
    expect(find.text('فصل: في أحكام الماء'), findsOneWidget);
    expect(find.text('فصل: في النية والترتيب'), findsNothing);
    // The page opens on where it sits: the book, then the fasl.
    expect(find.byType(FiqhLocation), findsOneWidget);
    expect(
      find.descendant(
        of: find.byType(FiqhLocation),
        matching: find.text(safinah),
      ),
      findsOneWidget,
    );

    // A swipe from the left moves to the next part, one at a time.
    await tester.drag(find.text('فصل: في أحكام الماء'), const Offset(400, 0));
    await tester.pumpAndSettle();
    expect(find.text('فصل: في موجبات الغسل'), findsOneWidget);
    expect(find.text('فصل: في أحكام الماء'), findsNothing);

    // Back returns to the contents.
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(find.byType(FiqhBookTocScreen), findsOneWidget);
  });
}
