// Morning and Evening Adhkar: cut from the Hisnul Muslim chapter the app
// already ships (no data of their own), counted per dhikr, started afresh
// each day, and reached from the Library's Adhkar card.

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_remix/flutter_remix.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:quran_app/core/theme/app_palette.dart';
import 'package:quran_app/core/theme/app_theme.dart';
import 'package:quran_app/features/adkar/data/adkar_database_data_source.dart';
import 'package:quran_app/features/adkar/data/adkar_table.dart';
import 'package:quran_app/features/adkar/domain/adhkar_routine.dart';
import 'package:quran_app/features/adkar/domain/adkar.dart';
import 'package:quran_app/features/adkar/domain/adkar_repository.dart';
import 'package:quran_app/features/adkar/presentation/adkar_provider.dart';
import 'package:quran_app/features/adkar/presentation/adkar_reader_screen.dart';
import 'package:quran_app/features/tools/presentation/widgets/adhkar_card.dart';
import 'package:quran_app/l10n/l10n.dart';
import 'package:quran_app/l10n/somali_fallback_localizations.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// Keeps counts in memory, like the real repository keeps them in prefs.
class _MemoryAdkarRepository implements AdkarRepository {
  final Map<String, int> counts = {};

  @override
  Future<List<AdkarCategory>> loadCategories() async => const [];
  @override
  Set<int> getFavoriteCategoryIds() => {};
  @override
  Future<void> setCategoryFavorite(int categoryId, {required bool value}) =>
      Future.value();
  @override
  int getCount(String key) => counts[key] ?? 0;
  @override
  Future<void> saveCount(String key, int count) async => counts[key] = count;
  @override
  Future<void> resetCategoryCounts(int categoryId) async =>
      counts.removeWhere((key, _) => key.startsWith('$categoryId:'));
  @override
  bool getShowTranslation() => true;
  @override
  Future<void> setShowTranslation({required bool value}) => Future.value();
}

/// The shipped catalog, read through the real seed and data source.
Future<List<AdkarCategory>> _shippedCatalog() async {
  sqfliteFfiInit();
  final db = await databaseFactoryFfi.openDatabase(inMemoryDatabasePath);
  for (final migration in AdkarTable.migrations) {
    for (final statement in migration.statements) {
      await db.execute(statement);
    }
  }
  final catalog = await AdkarDatabaseDataSource(db).getAllCategories();
  await db.close();
  return catalog;
}

const _source = AdkarCategory(
  id: AdhkarRoutine.sourceCategoryId,
  name: 'أذكار الصباح والمساء',
  items: [
    AdkarDhikr(
      id: 75,
      text: 'آية الكرسي',
      count: 1,
      translation: 'Ayat al-Kursi',
    ),
    AdkarDhikr(
      id: 77,
      text:
          '((أَصْبَحْنَا وَأَصْبَحَ الْمُلْكُ لِلَّهِ)). [ وإذا أمسى قال: أمسينا]',
      count: 1,
    ),
    AdkarDhikr(id: 83, text: 'حَسْبِيَ اللَّهُ', count: 1),
    AdkarDhikr(id: 93, text: 'إذا أصبح', count: 100),
    AdkarDhikr(id: 97, text: 'إذا أمسى', count: 3),
  ],
);

void main() {
  group('AdhkarRoutine', () {
    test('splits the chapter into a morning and an evening list', () {
      final morning = AdhkarRoutine.morning.from(const [_source])!;
      final evening = AdhkarRoutine.evening.from(const [_source])!;

      expect(morning.items.map((d) => d.id), [75, 76, 77, 83, 93]);
      expect(evening.items.map((d) => d.id), [75, 76, 77, 83, 97]);
      expect(morning.id, isNot(evening.id));

      // The evening note is gone from the morning text, the book's "((…))"
      // with it, and the evening list says the evening wording.
      expect(
        morning.items[2].text,
        'أَصْبَحْنَا وَأَصْبَحَ الْمُلْكُ لِلَّهِ.',
      );
      expect(evening.items[2].text, startsWith('أَمْسَيْنَا وَأَمْسَى'));

      // The restored Quls, and Hasbiyallah's seven.
      expect(morning.items[1].count, 3);
      // Three surahs, each in its own ornate brackets, then the count note.
      expect(morning.items[1].text.split('\n'), hasLength(4));
      expect('﴿'.allMatches(morning.items[1].text), hasLength(3));
      expect(morning.items[3].count, 7);
    });

    test('is null when the catalog lacks the chapter', () {
      expect(AdhkarRoutine.morning.from(const []), isNull);
    });

    test('picks the routine for the time of day', () {
      expect(
        AdhkarRoutine.forTime(DateTime(2026, 1, 1, 6)),
        AdhkarRoutine.morning,
      );
      expect(
        AdhkarRoutine.forTime(DateTime(2026, 1, 1, 18)),
        AdhkarRoutine.evening,
      );
      expect(
        AdhkarRoutine.forTime(DateTime(2026, 1, 1, 1)),
        AdhkarRoutine.evening,
      );
    });

    test('derives clean lists from the shipped Hisnul Muslim data', () async {
      final catalog = await _shippedCatalog();
      final morning = AdhkarRoutine.morning.from(catalog)!;
      final evening = AdhkarRoutine.evening.from(catalog)!;

      expect(morning.items, hasLength(23));
      expect(evening.items, hasLength(21));
      for (final dhikr in [...morning.items, ...evening.items]) {
        final id = '${dhikr.id}';
        expect(dhikr.text, isNot(contains('وإذا أمسى')), reason: id);
        expect(dhikr.count, isNotNull, reason: id);
        expect(dhikr.translation, isNotNull, reason: id);
        expect(dhikr.audioFilename, isNotNull, reason: id);
      }
      for (final dhikr in evening.items) {
        final id = '${dhikr.id}';
        expect(dhikr.text, isNot(contains('هَذَا الْيَوْمِ')), reason: id);
        expect(dhikr.text, isNot(contains('أَصْبَحْتُ')), reason: id);
        expect(dhikr.translation, isNot(contains('In the evening')));
      }
      for (final dhikr in morning.items) {
        expect(dhikr.translation, isNot(contains('for the evening')));
      }
      // Every evening swap still finds its words in the shipped text.
      String eveningText(int id) =>
          evening.items.firstWhere((d) => d.id == id).text;
      String morningText(int id) =>
          morning.items.firstWhere((d) => d.id == id).text;
      for (final id in [77, 78, 80, 81, 89, 90]) {
        expect(eveningText(id), isNot(morningText(id)), reason: '$id');
        expect(eveningText(id), contains('أَمْسَ'), reason: '$id');
      }
      expect(eveningText(77), isNot(contains('بَعْدَهُ')));
      expect(eveningText(78), contains('الْمَصِيرُ'));
      expect(eveningText(89), contains('وَهُدَاهَا'));
      expect(eveningText(89), contains('مَا فِيهَا'));
      expect(eveningText(89), isNot(contains('بَعْدَهُ')));
      // The restored Quls are the app's own Quran text, ayah for ayah.
      final quran = await databaseFactoryFfi.openDatabase(
        File('assets/quran_app.db').absolute.path,
        options: OpenDatabaseOptions(readOnly: true),
      );
      final ayat = await quran.query(
        'quran_text',
        columns: ['text'],
        where: 'surah_id IN (112, 113, 114) AND ayah_number > 1',
      );
      await quran.close();
      expect(ayat, hasLength(12));
      for (final ayah in ayat) {
        expect(morningText(76), contains(ayah['text']! as String));
      }

      expect(evening.items.map((d) => d.id), isNot(contains(93)));
      expect(morning.items.map((d) => d.id), isNot(contains(97)));
    });
  });

  group('Library Adhkar card', () {
    Future<void> pumpCard(
      WidgetTester tester, {
      Locale locale = const Locale('en'),
    }) async {
      tester.view.physicalSize = const Size(1080, 2340);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        ChangeNotifierProvider(
          create: (_) => AdkarProvider(
            _MemoryAdkarRepository(),
            categories: const [_source],
          ),
          child: MaterialApp(
            theme: AppTheme.light,
            locale: locale,
            supportedLocales: AppLocalizations.supportedLocales,
            localizationsDelegates: const [
              ...AppLocalizations.localizationsDelegates,
              ...somaliFallbackDelegates,
            ],
            home: const Scaffold(
              body: Padding(padding: EdgeInsets.all(16), child: AdhkarCard()),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    for (final locale in const [Locale('en'), Locale('so'), Locale('ar')]) {
      testWidgets('shows Morning and Evening side by side in '
          '${locale.languageCode}', (tester) async {
        await pumpCard(tester, locale: locale);
        final morning = find.byKey(const Key('adhkar-morning'));
        final evening = find.byKey(const Key('adhkar-evening'));
        expect(morning, findsOneWidget);
        expect(evening, findsOneWidget);
        expect(
          tester.getCenter(morning).dy,
          moreOrLessEquals(tester.getCenter(evening).dy),
        );
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('Morning opens the plain Arabic list: no counter, no '
        'translation, no restart', (tester) async {
      await pumpCard(tester);

      await tester.tap(find.byKey(const Key('adhkar-morning')));
      await tester.pumpAndSettle();

      final reader = tester.widget<AdkarReaderScreen>(
        find.byType(AdkarReaderScreen),
      );
      expect(reader.dailyAdhkar, isTrue);
      expect(reader.category.name, 'أذكار الصباح');
      expect(find.text('آية الكرسي'), findsOneWidget);
      // Translation is on in the preferences, but this page never shows it.
      expect(find.text('Ayat al-Kursi'), findsNothing);
      expect(find.byIcon(FlutterRemix.global_fill), findsNothing);
      expect(find.byIcon(FlutterRemix.global_line), findsNothing);
      expect(find.byIcon(FlutterRemix.restart_line), findsNothing);
      // Only a line between one dhikr and the next.
      expect(find.byType(Divider), findsNWidgets(4));
      // No recitation here, though these duas have audio elsewhere.
      expect(find.byKey(const Key('adkar-audio-controller')), findsNothing);
    });

    testWidgets('the Hisnul Muslim reader keeps its translation toggle', (
      tester,
    ) async {
      await tester.pumpWidget(
        ChangeNotifierProvider(
          create: (_) => AdkarProvider(
            _MemoryAdkarRepository(),
            categories: const [_source],
          ),
          child: MaterialApp(
            theme: AppTheme.light,
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: const AdkarReaderScreen(category: _source),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byIcon(FlutterRemix.global_fill), findsOneWidget);
      expect(find.text('Ayat al-Kursi'), findsOneWidget);
    });
  });

  test('the shipped lists drop the "((…))" and keep the counts', () async {
    final catalog = await _shippedCatalog();
    for (final routine in AdhkarRoutine.values) {
      final items = routine.from(catalog)!.items;
      for (final dhikr in items) {
        expect(dhikr.text, isNot(contains('((')), reason: '${dhikr.id}');
        expect(dhikr.text, isNot(contains('))')), reason: '${dhikr.id}');
      }
      final byId = {for (final d in items) d.id: d.text};
      // Counts keep their own brackets; the Qur'an keeps its ﴿…﴾.
      expect(byId[87], contains(AdhkarRoutine.redPhrases[87]));
      expect(byId[83], endsWith('(سَبْعَ مَرّاتٍ).'));
      expect(byId[75], contains('﴿'));
    }
  });

  group('red on the Morning/Evening page', () {
    late List<AdkarCategory> catalog;
    setUpAll(() async => catalog = await _shippedCatalog());

    /// Every piece of text the page prints in red.
    Future<List<String>> redOn(
      WidgetTester tester,
      AdkarCategory list, {
      bool dailyAdhkar = true,
    }) async {
      tester.view.physicalSize = const Size(1080, 2340);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        ChangeNotifierProvider(
          create: (_) =>
              AdkarProvider(_MemoryAdkarRepository(), categories: catalog),
          child: MaterialApp(
            theme: AppTheme.light,
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: AdkarReaderScreen(category: list, dailyAdhkar: dailyAdhkar),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final red = <String>[];
      for (final text in tester.widgetList<RichText>(find.byType(RichText))) {
        text.text.visitChildren((span) {
          if (span is TextSpan &&
              span.text != null &&
              span.style?.color == AppPalette.error) {
            red.add(span.text!);
          }
          return true;
        });
      }
      return red;
    }

    for (final routine in AdhkarRoutine.values) {
      testWidgets('${routine.name}: 6, 7, 9 and 15 whole, and only '
          'the (ثلاث مرات) of 13', (tester) async {
        final list = routine.from(catalog)!;
        final items = list.items;
        expect(
          [
            for (final n in [6, 7, 9, 13, 15]) items[n - 1].id,
          ],
          [80, 81, 83, 87, 89],
        );

        expect(await redOn(tester, list), [
          items[5].text,
          items[6].text,
          items[8].text,
          AdhkarRoutine.redPhrases[87],
          items[14].text,
        ]);
        // Dua 13's other words keep the page's own colour, and its text is
        // whole.
        expect(
          tester
              .widgetList<RichText>(find.byType(RichText))
              .map((t) => t.text.toPlainText()),
          contains(items[12].text),
        );
      });
    }

    testWidgets('nothing is red in the Hisnul Muslim chapter itself', (
      tester,
    ) async {
      final chapter = catalog.firstWhere(
        (c) => c.id == AdhkarRoutine.sourceCategoryId,
      );
      expect(await redOn(tester, chapter, dailyAdhkar: false), isEmpty);
    });
  });
}
