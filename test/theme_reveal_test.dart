import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:quran_app/features/settings/data/settings_repository_impl.dart';
import 'package:quran_app/features/settings/domain/settings_repository.dart';
import 'package:quran_app/features/settings/presentation/theme_provider.dart';
import 'package:quran_app/features/settings/presentation/theme_reveal.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  Finder overlay() => find.byKey(ThemeReveal.overlayKey);

  Future<ThemeProvider> pumpApp(WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final theme = ThemeProvider(
      SettingsRepositoryImpl(prefs),
      initialMode: AppThemeMode.light,
    );
    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: theme,
        child: ThemeReveal(
          child: Consumer<ThemeProvider>(
            builder: (context, theme, _) => MaterialApp(
              theme: ThemeData.light(),
              darkTheme: ThemeData.dark(),
              themeMode: theme.themeMode,
              themeAnimationDuration: Duration.zero,
              home: Builder(
                builder: (context) => Scaffold(
                  body: Center(
                    child: TextButton(
                      onPressed: () => unawaited(
                        context.read<ThemeProvider>().toggleDarkMode(context),
                      ),
                      child: const Text('toggle'),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    return theme;
  }

  testWidgets('a theme switch spreads out over the old frame, then clears', (
    tester,
  ) async {
    final theme = await pumpApp(tester);
    expect(overlay(), findsNothing);

    await tester.tap(find.text('toggle'));
    await tester.pump();
    expect(theme.themeMode, ThemeMode.dark);
    expect(overlay(), findsOneWidget);

    await tester.pump(ThemeReveal.duration ~/ 2);
    expect(overlay(), findsOneWidget);

    await tester.pumpAndSettle();
    expect(overlay(), findsNothing);
  });

  testWidgets('reduced motion snaps straight to the new theme', (tester) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    final theme = await pumpApp(tester);

    await tester.tap(find.text('toggle'));
    await tester.pump();
    expect(theme.themeMode, ThemeMode.dark);
    expect(overlay(), findsNothing);
  });
}
