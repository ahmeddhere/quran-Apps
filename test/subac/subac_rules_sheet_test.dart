// "How Subac AI works": opens by itself the first time a listened session
// starts, never again, never when AI listening is off, and always from
// Settings.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_app/core/theme/app_theme.dart';
import 'package:quran_app/features/settings/data/app_settings.dart';
import 'package:quran_app/features/subac/presentation/subac_rules_sheet.dart';
import 'package:quran_app/l10n/l10n.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  late AppSettings settings;

  Future<void> pump(
    WidgetTester tester,
    Future<void> Function(BuildContext) onTap,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        locale: const Locale('en'),
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: TextButton(
                onPressed: () => onTap(context),
                child: const Text('go'),
              ),
            ),
          ),
        ),
      ),
    );
  }

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    settings = AppSettings(await SharedPreferences.getInstance());
  });

  testWidgets('the first listened start shows the rules, once', (tester) async {
    await pump(tester, (c) => showSubacRulesFirstTime(c, settings));

    await tester.tap(find.text('go'));
    await tester.pumpAndSettle();
    expect(find.text('How Subac AI works'), findsOneWidget);
    expect(
      find.text('Each word you say right appears in green.'),
      findsOneWidget,
    );
    expect(settings.getSubacRulesSeen(), isTrue);

    await tester.tap(find.text('Got it'));
    await tester.pumpAndSettle();
    expect(find.text('How Subac AI works'), findsNothing);

    await tester.tap(find.text('go'));
    await tester.pumpAndSettle();
    expect(find.text('How Subac AI works'), findsNothing, reason: 'only once');
  });

  testWidgets('with AI listening off the rules do not interrupt', (
    tester,
  ) async {
    await settings.setSubacAiListening(value: false);
    await pump(tester, (c) => showSubacRulesFirstTime(c, settings));
    await tester.tap(find.text('go'));
    await tester.pumpAndSettle();
    expect(find.text('How Subac AI works'), findsNothing);
    expect(settings.getSubacRulesSeen(), isFalse, reason: 'still to be shown');
  });

  testWidgets('Settings can always open them again', (tester) async {
    await settings.setSubacRulesSeen();
    await pump(tester, showSubacRules);
    await tester.tap(find.text('go'));
    await tester.pumpAndSettle();
    expect(find.text('How Subac AI works'), findsOneWidget);
    expect(find.text('Got it'), findsOneWidget);
  });
}
