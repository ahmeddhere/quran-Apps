// The Adkar catalog lays out in the interface language's own direction —
// left-to-right in Somali and English, right-to-left in Arabic — while each
// topic's Arabic name is always shaped right-to-left.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:quran_app/core/theme/app_theme.dart';
import 'package:quran_app/features/adkar/domain/adkar.dart';
import 'package:quran_app/features/adkar/domain/adkar_repository.dart';
import 'package:quran_app/features/adkar/presentation/adkar_categories_screen.dart';
import 'package:quran_app/features/adkar/presentation/adkar_provider.dart';
import 'package:quran_app/features/adkar/presentation/widgets/adkar_category_row.dart';
import 'package:quran_app/l10n/l10n.dart';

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
  bool getShowTranslation() => true;
  @override
  Future<void> setShowTranslation({required bool value}) => Future.value();
}

const _name = 'أذكار الاستيقاظ من النوم';

void main() {
  Future<void> pumpCatalog(WidgetTester tester, Locale locale) async {
    await tester.pumpWidget(
      ChangeNotifierProvider(
        create: (_) => AdkarProvider(
          _FakeAdkarRepository(),
          categories: const [
            AdkarCategory(
              id: 1,
              name: _name,
              items: [AdkarDhikr(id: 1, text: 'الحمد لله')],
            ),
          ],
        ),
        child: MaterialApp(
          theme: AppTheme.light,
          locale: locale,
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          home: const AdkarCategoriesScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  /// Whether the row's number sits left of its star — the row reads LTR.
  bool numberBeforeStar(WidgetTester tester) {
    final row = find.byType(AdkarCategoryRow);
    final number = tester.getCenter(
      find.descendant(of: row, matching: find.text('1')),
    );
    final star = tester.getCenter(
      find.descendant(of: row, matching: find.byType(IconButton)),
    );
    return number.dx < star.dx;
  }

  testWidgets('in English the list reads left-to-right', (tester) async {
    await pumpCatalog(tester, const Locale('en'));

    expect(numberBeforeStar(tester), isTrue);
    final name = tester.widget<Text>(find.text(_name));
    expect(name.textDirection, TextDirection.rtl);
    expect(name.textAlign, TextAlign.left);
  });

  testWidgets('in Arabic the list reads right-to-left', (tester) async {
    await pumpCatalog(tester, const Locale('ar'));

    expect(numberBeforeStar(tester), isFalse);
    final name = tester.widget<Text>(find.text(_name));
    expect(name.textDirection, TextDirection.rtl);
    expect(name.textAlign, TextAlign.right);
  });
}
