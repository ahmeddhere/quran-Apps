import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:quran_app/core/theme/app_theme.dart';
import 'package:quran_app/features/tasbih/data/tasbih_repository_impl.dart';
import 'package:quran_app/features/tasbih/domain/tasbih_period.dart';
import 'package:quran_app/features/tasbih/presentation/tasbih_provider.dart';
import 'package:quran_app/features/tasbih/presentation/tasbih_screen.dart';
import 'package:quran_app/l10n/app_localizations.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<TasbihRepositoryImpl> _repo() async {
  SharedPreferences.setMockInitialValues({});
  return TasbihRepositoryImpl(await SharedPreferences.getInstance());
}

void main() {
  group('TasbihPeriod', () {
    test('weeks start on Saturday', () {
      // 2026-11-21 is a Saturday, 2026-11-27 a Friday.
      expect(
        TasbihPeriod.weekly.startOf(DateTime(2026, 11, 21, 15)),
        DateTime(2026, 11, 21),
      );
      expect(
        TasbihPeriod.weekly.startOf(DateTime(2026, 11, 27, 23, 59)),
        DateTime(2026, 11, 21),
      );
      expect(
        TasbihPeriod.weekly.nextStartAfter(DateTime(2026, 11, 27)),
        DateTime(2026, 11, 28),
      );
    });

    test('months roll over at the first, across a year end', () {
      expect(
        TasbihPeriod.monthly.startOf(DateTime(2026, 12, 31, 22)),
        DateTime(2026, 12),
      );
      expect(
        TasbihPeriod.monthly.nextStartAfter(DateTime(2026, 12, 31)),
        DateTime(2027),
      );
      expect(TasbihPeriod.none.startOf(DateTime(2026)), isNull);
    });
  });

  group('TasbihProvider tracking', () {
    test(
      'a daily dhikr starts over the next day; a no-reset one does not',
      () async {
        final repo = await _repo();
        var now = DateTime(2026, 11, 21, 10);
        final p = TasbihProvider(repo, clock: () => now);
        await p.setPeriodFor('subhanallah', TasbihPeriod.daily);
        for (var i = 0; i < 5; i++) {
          p.increment();
        }
        p.selectDhikr('alhamdulillah');
        for (var i = 0; i < 3; i++) {
          p.increment();
        }
        await Future<void>.delayed(Duration.zero);
        expect(p.progressFor(p.presets[0]).count, 5);
        p.dispose();

        now = DateTime(2026, 11, 22, 8);
        final next = TasbihProvider(repo, clock: () => now);
        expect(next.progressFor(next.presets[0]).count, 0);
        expect(next.progressFor(next.presets[1]).count, 3);
        next.dispose();
      },
    );

    test('a weekly dhikr keeps its count through the week', () async {
      final repo = await _repo();
      var now = DateTime(2026, 11, 21);
      final p = TasbihProvider(repo, clock: () => now);
      await p.setPeriodFor('subhanallah', TasbihPeriod.weekly);
      p.increment();
      now = DateTime(2026, 11, 27, 23);
      p.increment();
      expect(p.count, 2);
      await Future<void>.delayed(Duration.zero);
      now = DateTime(2026, 11, 28, 0, 5);
      p.increment();
      expect(p.count, 1);
      p.dispose();
    });

    test(
      'targets can be edited for any dhikr, not only the active one',
      () async {
        final repo = await _repo();
        final p = TasbihProvider(repo);
        await p.setTargetFor('astaghfirullah', 250);
        final dhikr = p.presets.firstWhere((d) => d.id == 'astaghfirullah');
        expect(p.progressFor(dhikr).target, 250);
        expect(p.activeDhikr.id, 'subhanallah');
        expect(p.target, 33);
        p.dispose();
      },
    );

    test('changing the target leaves the total count alone', () async {
      final repo = await _repo();
      final p = TasbihProvider(repo);
      for (var i = 0; i < 40; i++) {
        p.increment(); // one loop of 33, then 7
      }
      expect(p.total, 40);
      await p.setTarget(100);
      expect(p.total, 40);
      expect(p.loops, 1);
      await p.setTarget(10);
      expect(p.total, 40);
      p.increment();
      expect(p.total, 41);
      p.decrement();
      expect(p.total, 40);
      p.dispose();

      await Future<void>.delayed(Duration.zero);
      final reopened = TasbihProvider(repo);
      expect(reopened.total, 40);
      // 41 lifetime taps (the undone one still counts), 40 of them reset.
      expect(reopened.lifetimeTotal, 41);
      reopened.reset();
      expect(reopened.total, 0);
      expect(reopened.lifetimeTotal, 1);
      await Future<void>.delayed(Duration.zero);
      expect(repo.getLifetimeTotal(), 1);
      reopened.dispose();
    });

    test(
      'the daily log counts taps and completions, and undo takes one back',
      () async {
        final repo = await _repo();
        final now = DateTime(2026, 11, 21, 9);
        final p = TasbihProvider(repo, clock: () => now);
        await p.setTarget(3);
        for (var i = 0; i < 4; i++) {
          p.increment();
        }
        p.decrement();
        p.decrement(); // back across the loop boundary
        final entry = p.dailyLog['subhanallah']![tasbihDayKey(now)]!;
        expect(entry.taps, 2);
        expect(entry.completions, 0);
        await Future<void>.delayed(Duration.zero);
        final stored = repo.getDailyLog()['subhanallah']![tasbihDayKey(now)]!;
        expect(stored.taps, 2);
        p.dispose();
      },
    );

    test('each dhikr keeps its own count per tap', () async {
      final repo = await _repo();
      final now = DateTime(2026, 11, 21, 9);
      final p = TasbihProvider(repo, clock: () => now);
      await p.setStepFor('subhanallah', 10);
      expect(p.step, 10);
      expect(p.stepFor('alhamdulillah'), 1);

      // 33 target: 10, 20, 30, then 40 completes a loop and carries 7.
      for (var i = 0; i < 3; i++) {
        expect(p.increment(), isFalse);
      }
      expect(p.count, 30);
      expect(p.increment(), isTrue);
      expect(p.count, 7);
      expect(p.loops, 1);
      expect(p.total, 40);
      expect(p.lifetimeTotal, 40);

      // Undo takes one whole tap back, across the loop boundary.
      p.decrement();
      expect(p.count, 30);
      expect(p.loops, 0);
      expect(p.total, 30);
      final entry = p.dailyLog['subhanallah']![tasbihDayKey(now)]!;
      expect(entry.taps, 30);
      expect(entry.completions, 0);

      // Another dhikr still counts one at a time.
      p.selectDhikr('alhamdulillah');
      expect(p.step, 1);
      p.increment();
      expect(p.count, 1);
      p.dispose();

      await Future<void>.delayed(Duration.zero);
      final reopened = TasbihProvider(repo, clock: () => now);
      expect(reopened.stepFor('subhanallah'), 10);
      expect(reopened.stepFor('alhamdulillah'), 1);
      reopened.dispose();
    });

    test('a big step reports the milestone it crosses', () async {
      final repo = await _repo();
      final p = TasbihProvider(repo);
      await p.setStepFor('subhanallah', 60);
      p.increment();
      expect(p.lastMilestoneReached, isNull);
      p.increment(); // 60 → 120 passes 100
      expect(p.lastMilestoneReached, 100);
      p.dispose();
    });

    test(
      'a custom dhikr gets the reset period chosen when it is created',
      () async {
        final repo = await _repo();
        final p = TasbihProvider(repo);
        await p.addCustomDhikr(
          transliteration: 'Subhanallahi wa bihamdihi',
          arabicText: '',
          target: 100,
          period: TasbihPeriod.monthly,
        );
        expect(p.period, TasbihPeriod.monthly);
        expect(p.target, 100);
        p.dispose();
      },
    );
  });

  group('Tasbih UI', () {
    Widget host(TasbihProvider provider, Widget child) =>
        ChangeNotifierProvider<TasbihProvider>.value(
          value: provider,
          child: MaterialApp(
            theme: AppTheme.light,
            locale: const Locale('en'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: child,
          ),
        );

    testWidgets('the picker lists every dhikr with progress and target', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 2.75;
      addTearDown(tester.view.reset);
      final repo = await _repo();
      final provider = TasbihProvider(repo);
      provider.increment();
      await tester.pumpWidget(host(provider, const TasbihScreen()));

      await tester.tap(find.text('SubhanAllah').last);
      await tester.pumpAndSettle();

      expect(find.text('Your adhkar'), findsOneWidget);
      expect(find.text('of 33'), findsWidgets);
      expect(find.text('of 100'), findsWidgets);

      expect(find.byTooltip('Edit dhikr'), findsNothing);
      await tester.longPress(find.text('SubhanAllah').last);
      await tester.pumpAndSettle();
      expect(find.text('Reset schedule'), findsOneWidget);
      await tester.ensureVisible(find.widgetWithText(ChoiceChip, '99'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(ChoiceChip, '99'));
      await tester.ensureVisible(find.text('Daily'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Daily'));
      await tester.ensureVisible(find.text('Save'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();

      expect(provider.target, 99);
      expect(provider.period, TasbihPeriod.daily);
      await tester.pumpWidget(const SizedBox());
      provider.dispose();
    });
  });
}
