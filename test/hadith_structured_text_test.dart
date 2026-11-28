// The reader shows a hadith in the Books9 edition's own structure — the
// isnad, the matn on its panel, the compiler's remark under its own label —
// from `hadith_markup`, with each narrator, Quran quotation and rare word
// marked where the edition marks it (see `HadithMarkup`).

import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:quran_app/features/hadith/domain/hadith.dart';
import 'package:quran_app/features/hadith/domain/hadith_book.dart';
import 'package:quran_app/features/hadith/domain/hadith_chapter.dart';
import 'package:quran_app/features/hadith/domain/hadith_markup.dart';
import 'package:quran_app/features/hadith/presentation/hadith_page.dart';
import 'package:quran_app/features/hadith/presentation/hadith_provider.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:wakelock_plus/wakelock_plus.dart';
import 'package:wakelock_plus_platform_interface/wakelock_plus_platform_interface.dart';

import 'support/fake_hadith_repository.dart';

class _NoWakelock extends WakelockPlusPlatformInterface {
  @override
  Future<void> toggle({required bool enable}) async {}

  @override
  Future<bool> get enabled async => false;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() => wakelockPlusPlatformInstance = _NoWakelock());
  tearDown(
    () => wakelockPlusPlatformInstance = WakelockPlusPlatformInterface.instance,
  );

  const tirmidhi = HadithBook(
    id: 4,
    slug: 'tirmidhi',
    nameAr: 'سنن الترمذي',
    nameEn: 'Jami` at-Tirmidhi',
    sortOrder: 4,
  );
  const purity = HadithChapter(
    id: 10,
    bookId: 4,
    chapterNumber: 1,
    titleAr: 'كتاب الطهارة',
    titleEn: null,
  );

  // isnad · matn · remark, with a narrator, the Companion, a Quran
  // quotation and a rare word marked.
  const isnad = 'حدثنا قتيبة عن ابن عمر قال :';
  const matn = 'لا تقبل صلاة بغير طهور ﴿إنما الأعمال﴾ والغلول';
  const remark = 'قال أبو عيسى هذا حديث حسن';
  const text = '$isnad $matn\n$remark';
  const hadith = Hadith(
    id: 101,
    bookId: 4,
    chapterId: 10,
    hadithNumber: 1,
    reference: 'Jami` at-Tirmidhi 1',
    inBookReference: null,
    narrator: 'عبد الله بن عمر',
    arabicText: text,
    translationText: null,
    grade: 'صحيح',
    hadithKey: 'tirmidhi:1',
    volumePage: '1/5',
    hadithType: 'مرفوع',
  );
  const withEnglish = Hadith(
    id: 102,
    bookId: 4,
    chapterId: 10,
    hadithNumber: 2,
    reference: 'Jami` at-Tirmidhi 2',
    inBookReference: null,
    narrator: null,
    arabicText: text,
    translationText: 'English words.',
    grade: null,
    hadithKey: 'tirmidhi:2',
  );
  int at(String part) => text.indexOf(part);
  final markupJson = jsonEncode({
    'r': [isnad.length, isnad.length + 1, isnad.length + 1 + matn.length],
    's': [
      ['n', at('قتيبة'), at('قتيبة') + 'قتيبة'.length, 5533],
      ['c', at('ابن عمر'), at('ابن عمر') + 'ابن عمر'.length, 3600],
      ['q', at('﴿'), at('﴾') + 1],
      ['g', at('الغلول'), at('الغلول') + 'الغلول'.length, 7],
    ],
  });

  group('HadithMarkup.parse', () {
    test('reads the regions and spans of its own text', () {
      final markup = HadithMarkup.parse(text, markupJson)!;
      expect(markup.slice(markup.isnad), isnad);
      expect(markup.slice(markup.matn), matn);
      expect(markup.slice(markup.tail), remark);
      expect(markup.spans.map((s) => s.kind), [
        HadithSpanKind.narrator,
        HadithSpanKind.companion,
        HadithSpanKind.quran,
        HadithSpanKind.gharib,
      ]);
      expect(markup.spansIn(markup.isnad).map((s) => s.refId), [5533, 3600]);
      expect(
        markup.spansIn(markup.matn).map((s) => s.kind),
        [HadithSpanKind.quran, HadithSpanKind.gharib],
      );
    });

    test('is null rather than slicing out of range', () {
      expect(HadithMarkup.parse('قصير', markupJson), isNull);
      expect(HadithMarkup.parse(text, null), isNull);
      expect(HadithMarkup.parse(text, 'not json'), isNull);
    });
  });

  Future<void> open(
    WidgetTester tester, {
    required bool withMarkup,
    Hadith target = hadith,
  }) async {
    await tester.pumpWidget(
      ChangeNotifierProvider(
        create: (_) => HadithProvider(
          FakeHadithRepository(
            books: const [tirmidhi],
            chapters: const [purity],
            hadiths: const [hadith, withEnglish],
            markups: withMarkup
                ? {'tirmidhi:1': HadithMarkup.parse(text, markupJson)!}
                : const {},
            gharib: const {7: 'الخيانة في المغنم'},
          ),
          books: const [tirmidhi],
        ),
        child: MaterialApp(
          home: HadithPage(
            book: tirmidhi,
            initialHadithId: target.id,
            onSwitchDestination: (_) {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  String plain(WidgetTester tester, Key key) => tester
      .widget<RichText>(
        find.descendant(of: find.byKey(key), matching: find.byType(RichText)),
      )
      .text
      .toPlainText();

  testWidgets('the isnad, the matn and the compiler\'s remark read as one '
      'paragraph — no labels, no card — with the matn in bold', (
    tester,
  ) async {
    await open(tester, withMarkup: true);

    expect(plain(tester, const Key('hadith-text')), '$isnad $matn\n$remark');
    expect(find.text('الإسناد'), findsNothing);
    expect(find.text('قال المصنف'), findsNothing);

    final root =
        tester
                .widget<RichText>(
                  find.descendant(
                    of: find.byKey(const Key('hadith-text')),
                    matching: find.byType(RichText),
                  ),
                )
                .text
            as TextSpan;
    // Text.rich wraps the paragraph in the ambient text style's span.
    final paragraph = root.children!.single as TextSpan;
    final weights = [
      for (final part in paragraph.children!.cast<TextSpan>())
        if (part.toPlainText().trim().isNotEmpty)
          (part.toPlainText().trim(), part.style?.fontWeight),
    ];
    expect(weights, [
      (isnad, null),
      (matn, FontWeight.w700),
      (remark, null),
    ]);
  });

  testWidgets('the header gives type, volume, page and number on one '
      'line, above the Kitab', (tester) async {
    await open(tester, withMarkup: true);
    final facts = find.byKey(const Key('hadith-facts'));
    expect(facts, findsOneWidget);
    final shown = tester
        .widget<RichText>(
          find.descendant(of: facts, matching: find.byType(RichText)),
        )
        .text
        .toPlainText();
    expect(
      shown,
      'مرفوع | مجلد : 1 | صفحة : 5 | حديث : 1',
    );
    expect(
      tester.getTopLeft(facts).dy,
      lessThan(tester.getTopLeft(find.text('كتاب الطهارة')).dy),
    );
  });

  testWidgets('a hadith that has an English translation shows it under the '
      'text once translation is turned on', (tester) async {
    await open(tester, withMarkup: false, target: withEnglish);
    expect(find.text('English words.'), findsNothing);
    await tester.tap(find.byTooltip('Show translation'));
    await tester.pumpAndSettle();
    expect(find.text('English words.'), findsOneWidget);
  });

  testWidgets('a rare word opens its meaning', (tester) async {
    await open(tester, withMarkup: true);
    final matnText = tester.widget<RichText>(
      find.descendant(
        of: find.byKey(const Key('hadith-text')),
        matching: find.byType(RichText),
      ),
    );
    var tapped = false;
    matnText.text.visitChildren((span) {
      if (span is TextSpan && span.text == 'الغلول') {
        (span.recognizer! as dynamic).onTap();
        tapped = true;
      }
      return true;
    });
    expect(tapped, isTrue);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('hadith-gloss')), findsOneWidget);
    expect(find.text('الخيانة في المغنم'), findsOneWidget);
  });

  testWidgets('a hadith with no markup shows its text as one run', (
    tester,
  ) async {
    await open(tester, withMarkup: false);
    expect(find.byKey(const Key('hadith-text')), findsNothing);
    expect(find.textContaining(remark, findRichText: true), findsOneWidget);
  });

  test('every hadith of the bundled database has markup that fits its '
      'text, and nasai:1 is split where the edition splits it', () async {
    sqfliteFfiInit();
    final db = await databaseFactoryFfi.openDatabase(
      File('assets/quran_app.db').absolute.path,
      options: OpenDatabaseOptions(readOnly: true),
    );
    addTearDown(db.close);
    final rows = await db.rawQuery(
      'SELECT h.hadith_key, h.arabic_text, m.segments FROM hadith h '
      'LEFT JOIN hadith_markup m ON m.hadith_id = h.id',
    );
    final unfit = [
      for (final row in rows)
        if (HadithMarkup.parse(
              row['arabic_text']! as String,
              row['segments'] as String?,
            ) ==
            null)
          row['hadith_key'],
    ];
    expect(unfit, isEmpty);

    final nasai1 = rows.firstWhere((r) => r['hadith_key'] == 'nasai:1');
    final markup = HadithMarkup.parse(
      nasai1['arabic_text']! as String,
      nasai1['segments']! as String,
    )!;
    expect(markup.slice(markup.matn), startsWith('" إِذَا اسْتَيْقَظَ'));
    final names = [
      for (final s in markup.spansIn(markup.isnad))
        (s.kind, markup.text.substring(s.start, s.end), s.refId),
    ];
    expect(names.first, (
      HadithSpanKind.narrator,
      'قُتَيْبَةُ بْنُ سَعِيدٍ',
      5533,
    ));
    expect(names.last, (HadithSpanKind.companion, 'أَبِي هُرَيْرَةَ', 8447));
  });
}
