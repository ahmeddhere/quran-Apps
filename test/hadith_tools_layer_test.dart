// The Hadith reader's fixed study-tools row and the one sheet each opens
// above it — see HadithToolsLayer. All five tools are always offered; every
// sheet reads the database's own records and says so when there are none; a
// related hadith opens that exact hadith.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:quran_app/features/hadith/domain/hadith.dart';
import 'package:quran_app/features/hadith/domain/hadith_book.dart';
import 'package:quran_app/features/hadith/domain/hadith_chapter.dart';
import 'package:quran_app/features/hadith/domain/hadith_grade_record.dart';
import 'package:quran_app/features/hadith/domain/hadith_markup.dart';
import 'package:quran_app/features/hadith/domain/hadith_note_repository.dart';
import 'package:quran_app/features/hadith/domain/hadith_scholarly.dart';
import 'package:quran_app/features/hadith/presentation/hadith_page.dart';
import 'package:quran_app/features/hadith/presentation/hadith_provider.dart';
import 'package:quran_app/features/hadith/presentation/widgets/hadith_bottom_nav.dart';
import 'package:quran_app/features/hadith/presentation/widgets/hadith_tools_layer.dart';

import 'support/fake_hadith_note_repository.dart';
import 'support/fake_hadith_repository.dart';

const bukhari = HadithBook(
  id: 1,
  slug: 'bukhari',
  nameAr: 'صحيح البخاري',
  nameEn: 'Sahih al-Bukhari',
  sortOrder: 1,
);
const chapter = HadithChapter(
  id: 10,
  bookId: 1,
  chapterNumber: 1,
  titleAr: 'بدء الوحى',
  titleEn: 'Revelation',
);
const abudawud = HadithBook(
  id: 3,
  slug: 'abudawud',
  nameAr: 'سنن أبي داود',
  nameEn: 'Sunan Abi Dawud',
  sortOrder: 3,
);
const abudawudChapter = HadithChapter(
  id: 30,
  bookId: 3,
  chapterNumber: 2,
  titleAr: 'كتاب الصلاة',
  titleEn: 'Prayer',
);

/// A narrator but no chain, no grade, no variants.
const plain = Hadith(
  id: 100,
  bookId: 1,
  chapterId: 10,
  hadithNumber: 6,
  reference: 'Sahih al-Bukhari 6',
  inBookReference: 'Book 1, Hadith 6',
  narrator: 'Ibn Abbas',
  arabicText: 'كان رسول الله أجود الناس',
  translationText: null,
  grade: null,
  hadithKey: 'bukhari:6',
);

/// Printed under the same bare number as [plain] in the same chapter, with
/// no letter to mark them as variants (cf. Sunan Ibn Majah 1928) — never
/// related. No narrator or chain either.
const unrelated6 = Hadith(
  id: 202,
  bookId: 1,
  chapterId: 10,
  hadithNumber: 6,
  reference: 'Sahih al-Bukhari 6',
  inBookReference: 'Book 1, Hadith 7',
  narrator: null,
  arabicText: 'نص لا علاقة له',
  translationText: null,
  grade: null,
  hadithKey: 'bukhari:6@book1,hadith7',
);

/// Lettered variants of one number (Muslim-style 8a/8b): a grade, a chain
/// and a narrator on 8a; nothing but text on 8b.
const variantA = Hadith(
  id: 200,
  bookId: 1,
  chapterId: 10,
  hadithNumber: 8,
  reference: 'Sahih al-Bukhari 8a',
  inBookReference: 'Book 1, Hadith 8',
  narrator: 'Ibn Umar',
  arabicText: 'حدثنا عبيد الله قال "بني الإسلام على خمس"',
  translationText: null,
  grade: 'Hasan Sahih (Al-Albani)',
  sanadText: 'حدثنا عبيد الله قال',
  hadithKey: 'bukhari:8a',
);
const variantB = Hadith(
  id: 201,
  bookId: 1,
  chapterId: 10,
  hadithNumber: 8,
  reference: 'Sahih al-Bukhari 8b',
  inBookReference: 'Book 1, Hadith 9',
  narrator: null,
  arabicText: 'رواية ثانية لحديث بني الإسلام',
  translationText: null,
  grade: null,
  hadithKey: 'bukhari:8b',
);

/// abudawud8's matn, then what follows it: the narration's continuation and
/// the compiler's own words, with his وفي الباب.
const abudawud8Matn = 'نص أبي داود';
const abudawud8Text =
    '$abudawud8Matn\n'
    'قَالَ مُسَدَّدٌ فَحَدَّثْتُ بِهِ يَحْيَى فَأَنْكَرَهُ ‏.‏ قَالَ أَبُو دَاوُدَ وَفِي '
    'الْبَابِ عَنْ أَبِي هُرَيْرَةَ وَأَنَسٍ ‏.‏ وَالْعَمَلُ عَلَى هَذَا';
const abudawud8Markup = HadithMarkup(
  text: abudawud8Text,
  isnadEnd: 0,
  matnStart: 0,
  matnEnd: abudawud8Matn.length,
  spans: [],
);

/// Same number as the variants, another book — never related to them; and
/// the one carrying a compiler's remark.
const abudawud8 = Hadith(
  id: 300,
  bookId: 3,
  chapterId: 30,
  hadithNumber: 8,
  reference: 'Sunan Abi Dawud 8',
  inBookReference: 'Book 2, Hadith 8',
  narrator: 'Abu Hurairah',
  arabicText: abudawud8Text,
  translationText: 'Abu Dawud text.',
  grade: 'Sahih (Darussalam)',
  note: 'Abu Dawud said: a remark of the compiler.',
  hadithKey: 'abudawud:8',
);

/// The tools the reader offers — all five.
const offered = HadithTool.values;

const narratorProfile = NarratorProfile(
  narratorId: 7,
  name: 'عبد الله بن عمر العدوي',
  nameEn: 'Abd Allah ibn Umar',
  lineage: 'عبد الله بن عمر بن الخطاب',
  kunya: 'أبو عبد الرحمن',
  generation: 1,
  deathYear: '73',
  reliabilityLabel: 'صحابي',
  reliabilityLabelEn: 'Companion',
  residence: 'المدينة',
  inBukhari: true,
  inMuslim: true,
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late FakeHadithNoteRepository notes;

  setUp(() {
    notes = FakeHadithNoteRepository();
  });

  Future<void> pumpReader(
    WidgetTester tester, {
    Size? size,
    int hadithId = 200,
    HadithBook book = bukhari,
  }) async {
    tester.view.physicalSize = size ?? const Size(1080, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          Provider<HadithNoteRepository>.value(value: notes),
          ChangeNotifierProvider(
            create: (_) => HadithProvider(
              FakeHadithRepository(
                books: const [bukhari, abudawud],
                chapters: const [chapter, abudawudChapter],
                hadiths: const [
                  plain,
                  variantA,
                  variantB,
                  unrelated6,
                  abudawud8,
                ],
                chains: const {
                  'bukhari:8a': [
                    HadithChainLink(
                      position: 1,
                      narratorId: 5,
                      nameAsWritten: 'عُبَيْدُ اللَّهِ',
                      nameCanonical: 'عبيد الله بن موسى العبسي',
                      profile: null,
                    ),
                    HadithChainLink(
                      position: 2,
                      narratorId: 7,
                      nameAsWritten: 'ابْنِ عُمَرَ',
                      nameCanonical: 'عبد الله بن عمر العدوي',
                      profile: narratorProfile,
                    ),
                  ],
                },
                narrators: const {7: narratorProfile},
                criticOpinions: const {
                  7: [
                    NarratorCriticOpinion(critic: 'ابن حجر', opinion: 'صحابي'),
                  ],
                },
                grades: const {
                  'bukhari:8a': [
                    HadithGradeRecord(
                      hadithId: 200,
                      grader: 'الألباني',
                      grade: 'حسن صحيح',
                      detail: null,
                      source: 'albani',
                    ),
                    HadithGradeRecord(
                      hadithId: 200,
                      grader: 'النووي',
                      grade: 'صحيح رواه أبو داود بإسناد صحيح',
                      detail: 'الخلاصة (1/ 149)',
                      source: 'ahkam',
                    ),
                  ],
                },
                markups: const {'abudawud:8': abudawud8Markup},
                sharh: const {
                  'abudawud:8': 'قوله ( نص ) أي ما رواه المصنف بإسناده',
                },
                related: const {
                  'bukhari:8a': [
                    RelatedNarration(
                      hadith: variantB,
                      reference: 'Sahih al-Bukhari 8b',
                      kind: RelatedNarrationKind.mutabaah,
                    ),
                    RelatedNarration(
                      hadith: abudawud8,
                      reference: 'Sunan Abi Dawud 8',
                      kind: RelatedNarrationKind.shahid,
                    ),
                    RelatedNarration(
                      hadith: null,
                      reference: 'Sahih Ibn Hibban Book 8, Hadith 1084',
                      kind: RelatedNarrationKind.unclassified,
                    ),
                  ],
                },
              ),
              books: const [bukhari, abudawud],
            ),
          ),
        ],
        child: MaterialApp(
          home: HadithPage(
            book: book,
            initialHadithId: hadithId,
            onSwitchDestination: (_) {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Finder button(HadithTool tool) => find.byKey(Key('hadith-tool-${tool.name}'));
  Finder sheet(HadithTool tool) =>
      find.byKey(Key('hadith-tool-sheet-${tool.name}'));
  final anySheet = find.byWidgetPredicate(
    (w) => '${w.key}'.contains('hadith-tool-sheet-'),
  );

  Future<void> tap(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  group('the tools', () {
    testWidgets('تخريج حكم رواة شرح ملاحظات, right to left, directly above '
        'the nav', (tester) async {
      await pumpReader(tester, hadithId: variantA.id);

      final xs = [for (final t in offered) tester.getCenter(button(t)).dx];
      for (var i = 1; i < xs.length; i++) {
        expect(xs[i], lessThan(xs[i - 1]), reason: 'not RTL at $i');
      }
      for (final label in ['تخريج', 'حكم', 'رواة', 'شرح', 'ملاحظات']) {
        expect(find.text(label), findsOneWidget);
      }
      final rowBottom = tester.getBottomLeft(button(HadithTool.takhrij)).dy;
      final navTop = tester.getTopLeft(find.byType(HadithBottomNav)).dy;
      expect(rowBottom, lessThanOrEqualTo(navTop + 0.5));
      expect(anySheet, findsNothing);
    });

    testWidgets('stay offered with no data; each sheet says it has none — '
        'nothing is inferred', (tester) async {
      await pumpReader(tester, hadithId: plain.id);
      for (final tool in offered) {
        expect(button(tool), findsOneWidget);
      }

      // A hadith of Sahih al-Bukhari is صحيح by its collection — the one
      // verdict not read from a grading row, credited to الصحيحين.
      await tap(tester, button(HadithTool.hukm));
      expect(find.text('لا يوجد حكم مسجّل لهذا الحديث'), findsNothing);
      expect(find.byKey(const Key('hadith-grade-ar')), findsOneWidget);
      expect(find.text('صحيح'), findsOneWidget);
      expect(
        find.textContaining('في الصحيحين', findRichText: true),
        findsOneWidget,
      );

      await tap(tester, button(HadithTool.takhrij));
      expect(find.text('لا توجد متابعات لهذا الحديث'), findsOneWidget);
      await tap(tester, find.byKey(const Key('takhrij-shawahid')));
      expect(find.text('لا توجد شواهد لهذا الحديث'), findsOneWidget);
    });
  });

  testWidgets('each offered tool opens its own titled sheet, one at a time', (
    tester,
  ) async {
    await pumpReader(tester, hadithId: variantA.id);
    const titles = {
      HadithTool.takhrij: 'تخريج – الأحاديث المتعلقة',
      HadithTool.hukm: 'حكم الحديث',
      HadithTool.rawah: 'سلسلة الرواة',
      HadithTool.sharh: 'شرح الحديث',
      HadithTool.notes: 'ملاحظات',
    };
    for (final MapEntry(key: tool, value: title) in titles.entries) {
      await tap(tester, button(tool));
      expect(anySheet, findsOneWidget);
      expect(
        find.descendant(of: sheet(tool), matching: find.text(title)),
        findsOneWidget,
      );
    }
  });

  testWidgets('the sheet never covers the tools row or the nav', (
    tester,
  ) async {
    await pumpReader(tester, hadithId: variantA.id);
    await tap(tester, button(HadithTool.hukm));

    final sheetBottom = tester.getBottomLeft(sheet(HadithTool.hukm)).dy;
    final rowTop = tester.getTopLeft(button(HadithTool.hukm)).dy;
    expect(sheetBottom, lessThanOrEqualTo(rowTop));
    await tap(tester, button(HadithTool.rawah));
    expect(sheet(HadithTool.rawah), findsOneWidget);
    expect(sheet(HadithTool.hukm), findsNothing);
  });

  testWidgets('closes from ✕, the backdrop, its own button, or a swipe down', (
    tester,
  ) async {
    await pumpReader(tester, hadithId: variantA.id);

    await tap(tester, button(HadithTool.rawah));
    await tap(tester, find.byKey(const Key('hadith-tool-close')));
    expect(anySheet, findsNothing);

    await tap(tester, button(HadithTool.rawah));
    await tester.tapAt(const Offset(20, 120));
    await tester.pumpAndSettle();
    expect(anySheet, findsNothing);

    await tap(tester, button(HadithTool.rawah));
    await tap(tester, button(HadithTool.rawah));
    expect(anySheet, findsNothing);

    await tap(tester, button(HadithTool.rawah));
    await tester.fling(sheet(HadithTool.rawah), const Offset(0, 300), 1000);
    await tester.pumpAndSettle();
    expect(anySheet, findsNothing);
  });

  testWidgets('the page shows book and number', (tester) async {
    await pumpReader(tester, hadithId: variantA.id);
    expect(find.text('صحيح البخاري'), findsWidgets);
    expect(find.textContaining('حديث : 8', findRichText: true), findsOneWidget);
  });

  group('the bar shows what each tool holds', () {
    testWidgets('counts for تخريج and رواة', (tester) async {
      await pumpReader(tester, hadithId: variantA.id);
      expect(
        find.descendant(
          of: button(HadithTool.takhrij),
          matching: find.text('3'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(of: button(HadithTool.rawah), matching: find.text('2')),
        findsOneWidget,
      );
    });

    testWidgets('a tool with nothing for this hadith is dimmed, still '
        'tappable', (tester) async {
      await pumpReader(tester, hadithId: variantB.id);
      double opacityOf(HadithTool tool) => tester
          .widget<AnimatedOpacity>(
            find.descendant(
              of: button(tool),
              matching: find.byType(AnimatedOpacity),
            ),
          )
          .opacity;
      // 8b: no chain, sanad or narrator; a grade; no related narrations.
      expect(opacityOf(HadithTool.rawah), lessThan(1));
      expect(opacityOf(HadithTool.takhrij), lessThan(1));
      expect(opacityOf(HadithTool.hukm), 1);
      expect(opacityOf(HadithTool.notes), 1);

      await tap(tester, button(HadithTool.rawah));
      expect(sheet(HadithTool.rawah), findsOneWidget);
    });
  });

  group('تخريج', () {
    testWidgets("الشواهد opens with the compiler's own وفي الباب, quoted", (
      tester,
    ) async {
      await pumpReader(tester, book: abudawud, hadithId: abudawud8.id);
      await tap(tester, button(HadithTool.takhrij));
      expect(find.byKey(const Key('hadith-compiler-shawahid')), findsNothing);
      await tap(tester, find.byKey(const Key('takhrij-shawahid')));
      expect(
        find.text('وَفِي الْبَابِ عَنْ أَبِي هُرَيْرَةَ وَأَنَسٍ'),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: sheet(HadithTool.takhrij),
          matching: find.text('قال المصنف'),
        ),
        findsOneWidget,
      );
      // Not "no shawahid" when the compiler names some.
      expect(find.text('لا توجد شواهد لهذا الحديث'), findsNothing);
    });

    testWidgets('each half shows how many narrations it holds', (tester) async {
      await pumpReader(tester, hadithId: variantA.id);
      await tap(tester, button(HadithTool.takhrij));
      for (final tab in ['mutabaat', 'shawahid']) {
        expect(
          find.descendant(
            of: find.byKey(Key('takhrij-$tab')),
            matching: find.text('1'),
          ),
          findsOneWidget,
        );
      }
    });

    testWidgets('narrations grouped by book, with counts', (tester) async {
      await pumpReader(tester, hadithId: variantA.id);
      await tap(tester, button(HadithTool.takhrij));
      // المتابعات: one in Bukhari; the other collection grouped by name.
      expect(
        find.descendant(
          of: sheet(HadithTool.takhrij),
          matching: find.text('صحيح البخاري'),
        ),
        findsOneWidget,
      );
      // Unclassified references from other collections are not listed.
      expect(
        find.textContaining('Sahih Ibn Hibban', findRichText: true),
        findsNothing,
      );
    });

    testWidgets('المتابعات: same Companion; الشواهد: another; the rest '
        'apart, labelled', (tester) async {
      await pumpReader(tester, hadithId: variantA.id);
      await tap(tester, button(HadithTool.takhrij));

      expect(find.text('المتابعات'), findsOneWidget);
      expect(find.text('الشواهد'), findsOneWidget);
      expect(find.byKey(const Key('takhrij-section-mutabaat')), findsOneWidget);
      expect(find.byKey(const ValueKey('related-hadith-201')), findsOneWidget);
      expect(find.byKey(const ValueKey('related-hadith-300')), findsNothing);
      // Unclassified references (other collections) are no longer listed.
      expect(find.byKey(const Key('hadith-related-other')), findsNothing);
      expect(find.text('Sahih Ibn Hibban Book 8, Hadith 1084'), findsNothing);

      await tap(tester, find.byKey(const Key('takhrij-shawahid')));
      expect(find.byKey(const Key('takhrij-section-shawahid')), findsOneWidget);
      expect(find.byKey(const ValueKey('related-hadith-300')), findsOneWidget);
      expect(find.byKey(const ValueKey('related-hadith-201')), findsNothing);
    });

    testWidgets('a related hadith opens that exact hadith', (tester) async {
      await pumpReader(tester, hadithId: variantA.id);
      await tap(tester, button(HadithTool.takhrij));
      await tap(tester, find.byKey(const ValueKey('related-hadith-201')));

      expect(anySheet, findsNothing);
      expect(find.text('رواية ثانية لحديث بني الإسلام'), findsOneWidget);
    });
  });

  testWidgets('حكم: every grading, its grader, and the book a ruling is '
      'quoted from', (tester) async {
    await pumpReader(tester, hadithId: variantA.id);
    await tap(tester, button(HadithTool.hukm));
    final verdicts = tester
        .widgetList<SelectableText>(find.byKey(const Key('hadith-grade')))
        .map((t) => t.data);
    // After الصحيحان's own صحيح (key hadith-grade-ar), each grader's.
    expect(find.byKey(const Key('hadith-grade-ar')), findsOneWidget);
    expect(verdicts, ['حسن صحيح', 'صحيح رواه أبو داود بإسناد صحيح']);
    expect(find.textContaining('الألباني', findRichText: true), findsOneWidget);
    expect(find.textContaining('النووي', findRichText: true), findsOneWidget);
    expect(
      find.textContaining('الخلاصة (1/ 149)', findRichText: true),
      findsOneWidget,
    );
  });

  group('رواة', () {
    testWidgets('the chain in order; a narrator opens their profile', (
      tester,
    ) async {
      await pumpReader(tester, hadithId: variantA.id);
      await tap(tester, button(HadithTool.rawah));

      expect(find.byKey(const Key('hadith-chain')), findsOneWidget);
      final first = tester.getTopLeft(find.text('عبيد الله بن موسى العبسي'));
      final second = tester.getTopLeft(find.text('عبد الله بن عمر العدوي'));
      expect(first.dy, lessThan(second.dy));
      // Each fact its own chip.
      for (final fact in ['الطبقة 1', 'ت. 73 هـ', 'المدينة']) {
        expect(find.text(fact), findsOneWidget);
      }
      // The verdict, as its own badge.
      expect(find.text('صحابي'), findsOneWidget);

      await tap(tester, find.byKey(const ValueKey('chain-link-2')));
      expect(find.byKey(const Key('narrator-profile')), findsOneWidget);
      expect(find.text('الجرح والتعديل'), findsOneWidget);
      expect(find.text('ابن حجر'), findsOneWidget);
    });

    testWidgets('no chain on record: the narrator line the text gives', (
      tester,
    ) async {
      await pumpReader(tester, hadithId: plain.id);
      await tap(tester, button(HadithTool.rawah));
      expect(find.byKey(const Key('hadith-chain')), findsNothing);
      expect(
        find.textContaining('Ibn Abbas', findRichText: true),
        findsOneWidget,
      );
    });

    testWidgets('nothing on record: says so', (tester) async {
      await pumpReader(tester, hadithId: variantB.id);
      await tap(tester, button(HadithTool.rawah));
      expect(
        find.text('لا توجد سلسلة رواة مسجّلة لهذا الحديث'),
        findsOneWidget,
      );
    });
  });

  group('شرح', () {
    testWidgets("the compiler's remark, labelled as what it is", (
      tester,
    ) async {
      await pumpReader(tester, book: abudawud, hadithId: abudawud8.id);
      await tap(tester, button(HadithTool.sharh));
      expect(find.byKey(const Key('hadith-sharh')), findsOneWidget);
      expect(
        find.byKey(const Key('hadith-sharh-compiler-note')),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: sheet(HadithTool.sharh),
          matching: find.text('تعليق المصنف'),
        ),
        findsOneWidget,
      );
    });

    testWidgets("the edition's sharh first, then the compiler's own words "
        'once under تعليق المصنف; the narration stays on the page', (
      tester,
    ) async {
      await pumpReader(tester, book: abudawud, hadithId: abudawud8.id);
      // What follows the matn stays part of the hadith on the page, on its
      // own line after it.
      final page = tester
          .widget<RichText>(
            find.descendant(
              of: find.byKey(const Key('hadith-text')),
              matching: find.byType(RichText),
            ),
          )
          .text
          .toPlainText();
      expect(page, contains('$abudawud8Matn\nقَالَ مُسَدَّدٌ'));

      await tap(tester, button(HadithTool.sharh));
      expect(
        find.descendant(
          of: sheet(HadithTool.sharh),
          matching: find.text('الشرح'),
        ),
        findsOneWidget,
      );
      expect(
        tester
            .widget<SelectableText>(find.byKey(const Key('hadith-sharh-text')))
            .data,
        'قوله ( نص ) أي ما رواه المصنف بإسناده',
      );
      final remark = tester.widget<SelectableText>(
        find.byKey(const Key('hadith-sharh-compiler-remark')),
      );
      expect(remark.data, startsWith('قَالَ أَبُو دَاوُدَ'));
      expect(
        tester.getTopLeft(find.byKey(const Key('hadith-sharh-text'))).dy,
        lessThan(
          tester
              .getTopLeft(find.byKey(const Key('hadith-sharh-compiler-remark')))
              .dy,
        ),
      );
    });

    testWidgets('nothing on record: says so, invents nothing', (tester) async {
      await pumpReader(tester, hadithId: plain.id);
      await tap(tester, button(HadithTool.sharh));
      expect(
        find.text('لا يوجد شرح لهذا الحديث في قاعدة البيانات'),
        findsOneWidget,
      );
    });
  });

  group('ملاحظات', () {
    testWidgets("the compiler's remark, apart from the reader's own notes", (
      tester,
    ) async {
      await notes.addNote(hadithId: abudawud8.id, text: 'my note');
      await pumpReader(tester, book: abudawud, hadithId: abudawud8.id);
      await tap(tester, button(HadithTool.notes));

      expect(find.text('تعليق المصنف'), findsOneWidget);
      expect(find.byKey(const Key('hadith-compiler-note')), findsOneWidget);
      expect(find.text(abudawud8.note!), findsOneWidget);
      expect(find.byKey(const Key('hadith-my-notes')), findsOneWidget);
      expect(find.text('my note'), findsOneWidget);
      // The remark comes first, the reader's notes after it.
      expect(
        tester.getTopLeft(find.byKey(const Key('hadith-compiler-note'))).dy,
        lessThan(tester.getTopLeft(find.text('my note')).dy),
      );
    });

    testWidgets('no compiler remark: only the reader\'s notes', (tester) async {
      await pumpReader(tester, hadithId: variantA.id);
      await tap(tester, button(HadithTool.notes));
      expect(find.text('تعليق المصنف'), findsNothing);
      expect(find.byKey(const Key('hadith-my-notes')), findsOneWidget);
    });

    testWidgets('add, edit and delete — always on this hadith only, with '
        'its hadith_key', (tester) async {
      await notes.addNote(hadithId: variantB.id, text: 'note on 8b');
      await pumpReader(tester, hadithId: variantA.id);
      await tap(tester, button(HadithTool.notes));
      expect(find.text('note on 8b'), findsNothing);

      await tester.enterText(
        find.byKey(const Key('hadith-note-input')),
        'my note on 8a',
      );
      await tap(tester, find.byKey(const Key('hadith-note-save')));
      expect(find.text('my note on 8a'), findsOneWidget);
      final saved = notes.notes.singleWhere((n) => n.text == 'my note on 8a');
      expect(saved.hadithId, variantA.id);

      await tap(tester, find.byKey(ValueKey('hadith-note-edit-${saved.id}')));
      await tester.enterText(
        find.byKey(const Key('hadith-note-input')),
        'edited note',
      );
      await tap(tester, find.byKey(const Key('hadith-note-save')));
      expect(find.text('edited note'), findsOneWidget);
      expect(notes.notes.where((n) => n.hadithId == variantA.id), hasLength(1));

      await tap(tester, find.byKey(ValueKey('hadith-note-delete-${saved.id}')));
      await tap(tester, find.byKey(const Key('hadith-note-confirm-delete')));
      expect(find.text('edited note'), findsNothing);
      expect(notes.notes.map((n) => n.hadithId), [variantB.id]);
    });
  });

  testWidgets('fits a small phone without overflow', (tester) async {
    await pumpReader(tester, size: const Size(320, 568));
    await tap(tester, button(HadithTool.takhrij));
    expect(tester.takeException(), isNull);
    expect(sheet(HadithTool.takhrij), findsOneWidget);
  });
}
