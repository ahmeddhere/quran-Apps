import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:quran_app/core/theme/app_theme.dart';
import 'package:quran_app/core/theme/reader_chrome_tokens.dart';
import 'package:quran_app/core/widgets/sheet_body.dart';
import 'package:quran_app/features/quran/presentation/widgets/glass_app_bar.dart';
import 'package:quran_app/features/quran/presentation/widgets/reader_glass_capsule.dart';
import 'package:quran_app/features/settings/data/settings_repository_impl.dart';
import 'package:quran_app/features/settings/domain/settings_repository.dart';
import 'package:quran_app/features/settings/presentation/theme_provider.dart';
import 'package:quran_app/features/settings/presentation/widgets/app_bar_theme_toggle.dart';
import 'package:quran_app/l10n/l10n.dart';
import 'package:quran_app/l10n/somali_fallback_localizations.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('a reading page bar switches and saves the app theme', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final theme = ThemeProvider(
      SettingsRepositoryImpl(prefs),
      initialMode: AppThemeMode.light,
    );
    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: theme,
        child: Consumer<ThemeProvider>(
          builder: (context, theme, _) => MaterialApp(
            theme: AppTheme.light,
            darkTheme: AppTheme.dark,
            themeMode: theme.themeMode,
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            locale: const Locale('en'),
            home: const Scaffold(
              extendBodyBehindAppBar: true,
              appBar: GlassAppBar(actions: [AppBarThemeToggle()]),
              body: SheetBody(child: SizedBox.expand()),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final toggle = find.byType(AppBarThemeToggle);

    // The page's ink, as on the Mushaf's own bar.
    void expectBarInk(ThemeData data) {
      final glyph = tester.widget<SvgPicture>(
        find.descendant(of: toggle, matching: find.byType(SvgPicture)),
      );
      expect(
        glyph.colorFilter,
        ColorFilter.mode(data.colorScheme.onSurface, BlendMode.srcIn),
      );
    }

    expectBarInk(AppTheme.light);

    await tester.tap(toggle);
    await tester.pumpAndSettle();
    expect(theme.themeMode, ThemeMode.dark);
    expect(Theme.of(tester.element(toggle)).brightness, Brightness.dark);
    expect(prefs.getString(SettingsRepositoryImpl.themeModeKey), 'dark');
    expectBarInk(AppTheme.dark);

    await tester.tap(toggle);
    await tester.pumpAndSettle();
    expect(theme.themeMode, ThemeMode.light);
  });

  testWidgets("a reading page's bar is the Mushaf's floating capsule", (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: const Scaffold(
          extendBodyBehindAppBar: true,
          appBar: GlassAppBar(actions: [AppBarThemeToggle()]),
          body: SheetBody(
            child: Align(alignment: Alignment.topLeft, child: Text('page')),
          ),
        ),
      ),
    );

    final capsule = find.byType(ReaderGlassCapsule);
    expect(
      tester.getTopLeft(capsule),
      const Offset(
        ReaderChromeSizes.capsuleMargin,
        ReaderChromeSizes.capsuleGap,
      ),
    );
    expect(tester.getSize(capsule).height, ReaderChromeSizes.capsuleHeight);
    // The paper runs behind the glass; the text starts below it.
    expect(tester.getTopLeft(find.byType(SheetBody)).dy, 0);
    expect(
      tester.getTopLeft(find.text('page')).dy,
      greaterThanOrEqualTo(tester.getBottomLeft(capsule).dy),
    );
  });

  for (final (code, themeAtRight) in [
    ('en', true),
    ('so', true),
    ('ar', false),
  ]) {
    testWidgets('in "$code" the theme button is at the reading end, '
        'the bookmark beside it, whatever way the page reads', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          locale: Locale(code),
          localizationsDelegates: const [
            ...AppLocalizations.localizationsDelegates,
            ...somaliFallbackDelegates,
          ],
          supportedLocales: AppLocalizations.supportedLocales,
          // As the Hadith and Adkar pages are, for their Arabic text.
          home: const Directionality(
            textDirection: TextDirection.rtl,
            child: Scaffold(
              extendBodyBehindAppBar: true,
              appBar: GlassAppBar(
                actions: [Icon(Icons.bookmark), AppBarThemeToggle()],
              ),
            ),
          ),
        ),
      );

      final bar = tester.getCenter(find.byType(ReaderGlassCapsule)).dx;
      final theme = tester.getCenter(find.byType(AppBarThemeToggle)).dx;
      final bookmark = tester.getCenter(find.byIcon(Icons.bookmark)).dx;
      expect(theme > bar, themeAtRight);
      expect(theme > bookmark, themeAtRight);
    });
  }
}
