// The Adkar reader is one continuous page: every dhikr of the Dua laid out
// top to bottom, read by scrolling — no pages to swipe, no counter to tap —
// with the floating recitation controller only when the Dua has audio.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:quran_app/core/theme/app_theme.dart';
import 'package:quran_app/features/activity/domain/activity_log.dart';
import 'package:quran_app/features/activity/domain/activity_repository.dart';
import 'package:quran_app/features/activity/presentation/activity_provider.dart';
import 'package:quran_app/features/adkar/domain/adkar.dart';
import 'package:quran_app/features/adkar/domain/adkar_repository.dart';
import 'package:quran_app/features/adkar/presentation/adkar_provider.dart';
import 'package:quran_app/features/adkar/presentation/adkar_reader_screen.dart';
import 'package:quran_app/l10n/l10n.dart';
import 'package:quran_app/l10n/somali_fallback_localizations.dart';

class _FakeAdkarRepository implements AdkarRepository {
  @override
  Future<List<AdkarCategory>> loadCategories() async => const [];
  @override
  Set<int> getFavoriteCategoryIds() => {};
  @override
  Future<void> setCategoryFavorite(int categoryId, {required bool value}) =>
      Future.value();
  @override
  int getCount(String key) => 0;
  @override
  Future<void> saveCount(String key, int count) => Future.value();
  @override
  Future<void> resetCategoryCounts(int categoryId) => Future.value();
  @override
  bool getShowTranslation() => false;
  @override
  Future<void> setShowTranslation({required bool value}) => Future.value();
}

const _category = AdkarCategory(
  id: 1,
  name: 'أذكار الصباح',
  items: [
    AdkarDhikr(id: 1, text: 'الذكر الأول', count: 3),
    AdkarDhikr(id: 2, text: 'الذكر الثاني'),
    AdkarDhikr(id: 3, text: 'الذكر الثالث'),
  ],
);

const _categoryWithAudio = AdkarCategory(
  id: 2,
  name: 'أذكار المساء',
  items: [AdkarDhikr(id: 1, text: 'الذكر الأول', audioFilename: '75')],
);

Widget _app(AdkarCategory category, {Locale locale = const Locale('ar')}) {
  return ChangeNotifierProvider(
    create: (_) =>
        AdkarProvider(_FakeAdkarRepository(), categories: [category]),
    child: MaterialApp(
      theme: AppTheme.light,
      locale: locale,
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: const [
        ...AppLocalizations.localizationsDelegates,
        ...somaliFallbackDelegates,
      ],
      home: AdkarReaderScreen(category: category),
    ),
  );
}

void main() {
  for (final locale in const [Locale('ar'), Locale('en'), Locale('so')]) {
    testWidgets('every dhikr is on one scrolling page, in '
        '${locale.languageCode}', (tester) async {
      await tester.pumpWidget(_app(_category, locale: locale));
      await tester.pumpAndSettle();

      expect(find.byType(PageView), findsNothing);
      for (final dhikr in _category.items) {
        expect(find.text(dhikr.text), findsOneWidget);
      }
      expect(find.byType(SingleChildScrollView), findsOneWidget);
    });
  }

  testWidgets('no audio controller for a Dua without recitation', (
    tester,
  ) async {
    await tester.pumpWidget(_app(_category));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('adkar-audio-controller')), findsNothing);
  });

  testWidgets('a floating play/stop controller for a Dua with recitation', (
    tester,
  ) async {
    await tester.pumpWidget(_app(_categoryWithAudio));
    await tester.pump();
    expect(find.byKey(const Key('adkar-audio-controller')), findsOneWidget);
    expect(find.byTooltip('تشغيل'), findsOneWidget);
  });

  testWidgets('a dhikr left on screen is logged for the Activity Report', (
    tester,
  ) async {
    final activity = ActivityProvider(
      _MemoryActivityRepo(),
      isForeground: () => true,
    );
    addTearDown(activity.dispose);
    await tester.pumpWidget(
      ChangeNotifierProvider.value(value: activity, child: _app(_category)),
    );
    await tester.pump();
    final today = activity.now;

    // Not long enough yet.
    await tester.pump(const Duration(seconds: 3));
    expect(activity.dayOf(today)?.adkarTaps[_category.id], isNull);

    await tester.pump(const Duration(seconds: 4));
    final day = activity.dayOf(today)!;
    expect(day.adkarTaps[_category.id], {1: 3, 2: 1, 3: 1});
    expect(day.adkarCompleted, {_category.id});
    await tester.pump(const Duration(seconds: 2));
  });

  testWidgets('the top bar hides after 5 s idle and a page tap brings it '
      'back', (tester) async {
    await tester.pumpWidget(_app(_category));
    await tester.pumpAndSettle();
    final increase = find.byKey(const Key('adkar-font-increase'));
    expect(increase.hitTestable(), findsOneWidget);

    await tester.pump(const Duration(seconds: 4));
    await tester.pumpAndSettle();
    expect(increase.hitTestable(), findsOneWidget);

    await tester.pump(const Duration(seconds: 2));
    await tester.pumpAndSettle();
    expect(increase.hitTestable(), findsNothing);

    await tester.tap(find.text('الذكر الثاني'));
    await tester.pumpAndSettle();
    expect(increase.hitTestable(), findsOneWidget);

    // Idle again: gone again.
    await tester.pump(const Duration(seconds: 6));
    await tester.pumpAndSettle();
    expect(increase.hitTestable(), findsNothing);
  });

  testWidgets('A+ and A− in the top bar grow and shrink the text', (
    tester,
  ) async {
    await tester.pumpWidget(_app(_category));
    await tester.pumpAndSettle();
    double size() =>
        tester.widget<Text>(find.text('الذكر الأول')).style!.fontSize!;
    final start = size();

    expect(find.text('A+'), findsOneWidget);
    expect(find.text('A−'), findsOneWidget);
    await tester.tap(find.byKey(const Key('adkar-font-increase')));
    await tester.pumpAndSettle();
    expect(size(), greaterThan(start));

    await tester.tap(find.byKey(const Key('adkar-font-decrease')));
    await tester.tap(find.byKey(const Key('adkar-font-decrease')));
    await tester.pumpAndSettle();
    expect(size(), lessThan(start));
    await tester.pump(const Duration(seconds: 6));
  });
}

class _MemoryActivityRepo implements ActivityRepository {
  @override
  Map<String, ActivityDay> loadDays() => {};
  @override
  KhatmaProgress loadKhatma() => KhatmaProgress();
  @override
  Future<void> saveDays(Map<String, ActivityDay> days) async {}
  @override
  Future<void> saveKhatma(KhatmaProgress k) async {}
}
