import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:quran_app/features/settings/data/settings_repository_impl.dart';
import 'package:quran_app/features/translation/presentation/translation_picker_sheet.dart';
import 'package:quran_app/features/translation/presentation/translation_provider.dart';
import 'package:quran_app/features/translation/presentation/widgets/translation_list_tile.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/fake_translation_repository.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<TranslationProvider> pump(
    WidgetTester tester,
    FakeTranslationRepository repo,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final provider = TranslationProvider(
      SettingsRepositoryImpl(prefs),
      repository: repo,
    );
    await tester.pumpWidget(
      ChangeNotifierProvider<TranslationProvider>.value(
        value: provider,
        child: MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () => showTranslationPicker(context),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      ),
    );
    return provider;
  }

  testWidgets('lists editions grouped by language and selects one', (
    tester,
  ) async {
    final provider = await pump(tester, FakeTranslationRepository());
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    expect(find.text('English'), findsWidgets);
    expect(find.text('Urdu'), findsWidgets);
    expect(find.byType(TranslationListTile), findsWidgets);

    await tester.tap(find.text('Urdu - Junagarhi'));
    await tester.pumpAndSettle();

    expect(provider.selectedEditionKey, 'urdu_junagarhi');
  });

  testWidgets('an offline list shows a retry affordance', (tester) async {
    await pump(tester, FakeTranslationRepository()..offline = true);
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    expect(find.text('Try again'), findsOneWidget);
  });

  testWidgets('the search field filters the list', (tester) async {
    await pump(tester, FakeTranslationRepository());
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField), 'urdu');
    await tester.pumpAndSettle();

    expect(find.byType(TranslationListTile), findsOneWidget);
    expect(find.text('Urdu - Junagarhi'), findsOneWidget);
  });
}
