// The Adkar reader pages like the Mushaf and the Hadith reader: the next
// dhikr comes in from the left, so a swipe from left to right advances, and
// a swipe from right to left goes back. Holds in every interface language.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:quran_app/core/theme/app_theme.dart';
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
    AdkarDhikr(id: 1, text: 'الذكر الأول'),
    AdkarDhikr(id: 2, text: 'الذكر الثاني'),
  ],
);

void main() {
  for (final locale in const [Locale('ar'), Locale('en'), Locale('so')]) {
    testWidgets('swiping left-to-right advances, in ${locale.languageCode}', (
      tester,
    ) async {
      await tester.pumpWidget(
        ChangeNotifierProvider(
          create: (_) => AdkarProvider(
            _FakeAdkarRepository(),
            categories: const [_category],
          ),
          child: MaterialApp(
            theme: AppTheme.light,
            locale: locale,
            supportedLocales: AppLocalizations.supportedLocales,
            localizationsDelegates: const [
              ...AppLocalizations.localizationsDelegates,
              ...somaliFallbackDelegates,
            ],
            home: const AdkarReaderScreen(category: _category),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final pages = find.byKey(const Key('adkar-reader-page-view'));
      expect(find.text('الذكر الأول'), findsOneWidget);

      // Right-to-left swipe from the first dhikr: nothing before it.
      await tester.fling(pages, const Offset(-400, 0), 1500);
      await tester.pumpAndSettle();
      expect(find.text('الذكر الأول'), findsOneWidget);

      // Left-to-right swipe: the next dhikr.
      await tester.fling(pages, const Offset(400, 0), 1500);
      await tester.pumpAndSettle();
      expect(find.text('الذكر الثاني'), findsOneWidget);

      // And back.
      await tester.fling(pages, const Offset(-400, 0), 1500);
      await tester.pumpAndSettle();
      expect(find.text('الذكر الأول'), findsOneWidget);
    });
  }
}
