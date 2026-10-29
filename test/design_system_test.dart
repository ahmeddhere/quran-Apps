// The design system's own guarantees: page transitions follow the reading
// direction and honour reduce-motion, and the shared components resolve
// every colour from the theme in both brightnesses.

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_app/core/theme/app_colors.dart';
import 'package:quran_app/core/theme/app_theme.dart';
import 'package:quran_app/core/theme/app_transitions.dart';
import 'package:quran_app/core/widgets/empty_state.dart';
import 'package:quran_app/core/widgets/error_view.dart';
import 'package:quran_app/core/widgets/loading_view.dart';
import 'package:quran_app/core/widgets/progress_gauge.dart';
import 'package:quran_app/core/widgets/section_header.dart';
import 'package:quran_app/core/widgets/sheet_body.dart';
import 'package:quran_app/core/widgets/status_pill.dart';
import 'package:quran_app/l10n/l10n.dart';

void main() {
  Widget app({
    required Widget home,
    ThemeData? theme,
    Locale locale = const Locale('en'),
    bool reduceMotion = false,
  }) {
    return MaterialApp(
      theme: theme ?? AppTheme.light,
      locale: locale,
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(disableAnimations: reduceMotion),
        child: child!,
      ),
      home: home,
    );
  }

  /// Pushes a screen keyed `next` from a button on the home screen.
  Widget pusher(Route<void> Function() route) => Builder(
    builder: (context) => Scaffold(
      body: Center(
        child: TextButton(
          onPressed: () => Navigator.of(context).push(route()),
          child: const Text('go'),
        ),
      ),
    ),
  );

  Route<void> forwardRoute() => MaterialPageRoute<void>(
    builder: (_) => const Scaffold(key: Key('next'), body: Text('next')),
  );

  /// The entering page's horizontal offset partway through its transition.
  Future<double> midTransitionX(WidgetTester tester) async {
    await tester.tap(find.text('go'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 60));
    return tester.getTopLeft(find.byKey(const Key('next'))).dx;
  }

  group('forward page transition', () {
    testWidgets('enters from the trailing side in a left-to-right language', (
      tester,
    ) async {
      await tester.pumpWidget(app(home: pusher(forwardRoute)));
      expect(await midTransitionX(tester), greaterThan(0));
      await tester.pumpAndSettle();
      expect(tester.getTopLeft(find.byKey(const Key('next'))).dx, 0);
    });

    testWidgets('mirrors in Arabic, entering from the left', (tester) async {
      await tester.pumpWidget(
        app(home: pusher(forwardRoute), locale: const Locale('ar')),
      );
      expect(await midTransitionX(tester), lessThan(0));
      await tester.pumpAndSettle();
    });

    testWidgets('arrives at once when the platform asks for reduced motion', (
      tester,
    ) async {
      await tester.pumpWidget(
        app(home: pusher(forwardRoute), reduceMotion: true),
      );
      expect(await midTransitionX(tester), 0);
      await tester.pumpAndSettle();
    });
  });

  group('fade-through route', () {
    Route<void> peerRoute() => FadeThroughPageRoute<void>(
      builder: (_) => const Scaffold(key: Key('next'), body: Text('next')),
    );

    testWidgets('fades in without travelling sideways', (tester) async {
      await tester.pumpWidget(app(home: pusher(peerRoute)));
      await tester.tap(find.text('go'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 120));

      final fade = tester.widget<FadeTransition>(
        find
            .ancestor(
              of: find.byKey(const Key('next')),
              matching: find.byType(FadeTransition),
            )
            .last,
      );
      expect(fade.opacity.value, inExclusiveRange(0, 1));
      await tester.pumpAndSettle();
      expect(tester.getTopLeft(find.byKey(const Key('next'))), Offset.zero);
    });

    testWidgets('pops back to the screen beneath', (tester) async {
      await tester.pumpWidget(app(home: pusher(peerRoute)));
      await tester.tap(find.text('go'));
      await tester.pumpAndSettle();
      expect(find.text('next'), findsOneWidget);

      tester.state<NavigatorState>(find.byType(Navigator)).pop();
      await tester.pumpAndSettle();
      expect(find.text('next'), findsNothing);
      expect(find.text('go'), findsOneWidget);
    });
  });

  group('tab switching', () {
    late Route<dynamic> root;
    late NavigatorState navigator;

    Widget tabApp() => MaterialApp(
      theme: AppTheme.light,
      navigatorObservers: [TabSwitcher.instance],
      home: Builder(
        builder: (context) {
          root = ModalRoute.of(context)!;
          navigator = Navigator.of(context);
          return const Scaffold(body: Text('root'));
        },
      ),
    );

    Route<void> tab(String name) =>
        FadeThroughPageRoute<void>(builder: (_) => Scaffold(body: Text(name)));

    double opacityOf(WidgetTester tester, String text) {
      var opacity = 1.0;
      tester.element(find.text(text)).visitAncestorElements((element) {
        final widget = element.widget;
        if (widget is FadeTransition) opacity *= widget.opacity.value;
        if (widget is Opacity) opacity *= widget.opacity;
        return true;
      });
      return opacity;
    }

    testWidgets('a peer fades in over the tab being left, never the root', (
      tester,
    ) async {
      await tester.pumpWidget(tabApp());
      unawaited(navigator.push(tab('fiqh')));
      await tester.pumpAndSettle();

      TabSwitcher.instance.switchTo(
        root,
        () => unawaited(navigator.push(tab('hadith'))),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 60));

      // Mid-fade: the tab being left is still fully there underneath, and
      // the root never came back on stage.
      expect(opacityOf(tester, 'fiqh'), 1);
      expect(opacityOf(tester, 'hadith'), inExclusiveRange(0, 1));
      expect(find.text('root'), findsNothing);

      await tester.pumpAndSettle();
      // Once in, the screen it replaced is gone: Back goes to the root.
      expect(find.text('fiqh', skipOffstage: false), findsNothing);
      navigator.pop();
      await tester.pumpAndSettle();
      expect(find.text('root'), findsOneWidget);
    });

    testWidgets('returning paints the root first, then fades the top away', (
      tester,
    ) async {
      await tester.pumpWidget(tabApp());
      unawaited(navigator.push(tab('hadith')));
      unawaited(
        navigator.push(
          MaterialPageRoute<void>(
            builder: (_) => const Scaffold(body: Text('chapter')),
          ),
        ),
      );
      await tester.pumpAndSettle();

      unawaited(TabSwitcher.instance.returnTo(root));
      await tester.pump();
      // Held: the root is painting underneath, the screen on top untouched.
      expect(find.text('root'), findsOneWidget);
      expect(opacityOf(tester, 'chapter'), 1);

      // After the hold, the in-between tab is dropped and the detail screen
      // fades — no sideways travel, unlike its ordinary Back.
      await tester.pump();
      await tester.pump();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 60));
      expect(find.text('hadith', skipOffstage: false), findsNothing);
      expect(opacityOf(tester, 'chapter'), inExclusiveRange(0, 1));
      expect(tester.getTopLeft(find.text('chapter')).dx, 0);
      expect(tester.getTopLeft(find.text('root')).dx, 0);

      await tester.pumpAndSettle();
      expect(find.text('chapter'), findsNothing);
      expect(find.text('root'), findsOneWidget);
    });

    testWidgets('Back from a tab holds until what is beneath has painted', (
      tester,
    ) async {
      await tester.pumpWidget(tabApp());
      String? result;
      unawaited(
        navigator
            .push<String>(
              FadeThroughPageRoute<String>(
                builder: (_) => const Scaffold(body: Text('sessions')),
              ),
            )
            .then((value) => result = value),
      );
      await tester.pumpAndSettle();
      expect(find.text('root'), findsNothing);

      navigator.pop('page 42');
      await tester.pump();
      // The result is handed over at once, so the screen beneath can act on
      // it before it shows; the tab itself has not started fading.
      await tester.pump();
      expect(result, 'page 42');
      expect(find.text('root'), findsOneWidget);
      expect(opacityOf(tester, 'sessions'), 1);

      await tester.pumpAndSettle();
      expect(find.text('sessions'), findsNothing);
    });
  });

  group('shared components', () {
    for (final (name, theme) in [
      ('light', AppTheme.light),
      ('dark', AppTheme.dark),
    ]) {
      testWidgets('render in the $name theme', (tester) async {
        var retried = false;
        await tester.pumpWidget(
          app(
            theme: theme,
            home: Scaffold(
              body: ListView(
                children: [
                  const SectionHeader('Downloaded'),
                  const Wrap(
                    children: [
                      StatusPill(label: 'On', tone: StatusTone.primary),
                      StatusPill(
                        label: 'Active',
                        tone: StatusTone.accent,
                        filled: true,
                      ),
                      StatusPill(label: 'Page'),
                      StatusPill(label: 'Done', tone: StatusTone.success),
                      StatusPill(label: 'Low', tone: StatusTone.warning),
                      StatusPill(label: 'Failed', tone: StatusTone.error),
                    ],
                  ),
                  const SizedBox(height: 120, child: LoadingView()),
                  SizedBox(
                    height: 360,
                    child: ErrorView(
                      title: 'Could not load',
                      message: 'Check your connection.',
                      onRetry: () => retried = true,
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
        await tester.pump(const Duration(milliseconds: 400));

        // Sentence case — never an all-caps tracked eyebrow.
        expect(find.text('Downloaded'), findsOneWidget);
        expect(find.text('Active'), findsOneWidget);
        expect(find.byType(ProgressGauge), findsOneWidget);

        final errorIcon = tester.widget<Icon>(
          find
              .descendant(
                of: find.byType(EmptyState),
                matching: find.byType(Icon),
              )
              .first,
        );
        expect(errorIcon.color, theme.colorScheme.error);

        await tester.tap(find.text('Retry'));
        expect(retried, isTrue);
      });
    }

    testWidgets('a section header is a quiet sentence-case label', (
      tester,
    ) async {
      await tester.pumpWidget(
        app(home: const Scaffold(body: SectionHeader('Quick actions'))),
      );
      final text = tester.widget<Text>(find.text('Quick actions'));
      final scheme = AppTheme.light.colorScheme;
      expect(text.style?.color, scheme.onSurfaceVariant);
      expect(text.style?.letterSpacing, lessThan(0.5));
    });

    testWidgets('a sheet body is white Material under a navy frame', (
      tester,
    ) async {
      await tester.pumpWidget(
        app(
          home: Scaffold(
            appBar: AppBar(title: const Text('Tools')),
            body: const SheetBody(child: ListTile(title: Text('Tasbih'))),
          ),
        ),
      );
      final theme = AppTheme.light;
      final sheet = tester.widget<Material>(
        find
            .ancestor(of: find.text('Tasbih'), matching: find.byType(Material))
            .first,
      );
      expect(sheet.color, theme.colorScheme.surface);
      final scaffold = tester.widget<Scaffold>(find.byType(Scaffold));
      expect(scaffold.backgroundColor, isNull);
      expect(theme.scaffoldBackgroundColor, const Color(0xFF010736));
    });
  });

  group('light to dark switching', () {
    Widget themed(ThemeMode mode) => MaterialApp(
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      themeMode: mode,
      home: Scaffold(
        appBar: AppBar(title: const Text('Tools')),
        body: SheetBody(
          child: Builder(
            builder: (context) => Column(
              children: [
                FilledButton(onPressed: () {}, child: const Text('Go')),
                Text(
                  'accent',
                  style: TextStyle(color: AppColors.of(context).accent),
                ),
              ],
            ),
          ),
        ),
      ),
    );

    testWidgets('eases every token across without errors', (tester) async {
      await tester.pumpWidget(themed(ThemeMode.light));
      Color accent() => tester.widget<Text>(find.text('accent')).style!.color!;
      expect(accent(), AppColors.light.accent);

      await tester.pumpWidget(themed(ThemeMode.dark));
      await tester.pump(const Duration(milliseconds: 120));
      // Mid-animation the extension is interpolated, not snapped.
      expect(accent(), isNot(AppColors.light.accent));
      expect(accent(), isNot(AppColors.dark.accent));
      await tester.pumpAndSettle();
      expect(accent(), AppColors.dark.accent);

      final button = tester.widget<ButtonStyleButton>(
        find.byType(FilledButton),
      );
      expect(
        button.style?.backgroundColor?.resolve({}) ??
            Theme.of(
              tester.element(find.text('Go')),
            ).filledButtonTheme.style!.backgroundColor!.resolve({}),
        AppColors.dark.actionFill,
      );
      expect(tester.takeException(), isNull);
    });
  });
}
