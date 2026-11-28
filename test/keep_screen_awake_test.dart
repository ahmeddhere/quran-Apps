// The app-wide screen wakelock.
//
// One holder, mounted above the navigator for as long as the app is open. The
// rules being checked: it is taken on mount; no route coming or going touches
// it; leaving the foreground does not release it (the platform's lock is
// scoped to the app's window and stops applying by itself), and coming back
// re-asserts it; a rotation does not re-request it.

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_app/core/utils/keep_screen_awake.dart';
import 'package:wakelock_plus/wakelock_plus.dart';
import 'package:wakelock_plus_platform_interface/wakelock_plus_platform_interface.dart';

/// Stands in for the platform, recording what it was asked for.
///
/// The real implementations are method channels with no binding behind them in
/// a widget test, so this is what makes the request observable at all.
class _RecordingWakelock extends WakelockPlusPlatformInterface {
  final List<bool> requests = <bool>[];
  bool _enabled = false;

  @override
  Future<void> toggle({required bool enable}) async {
    requests.add(enable);
    _enabled = enable;
  }

  @override
  Future<bool> get enabled async => _enabled;
}

void main() {
  late _RecordingWakelock platform;

  setUp(() {
    platform = _RecordingWakelock();
    wakelockPlusPlatformInstance = platform;
  });

  tearDown(() {
    wakelockPlusPlatformInstance = WakelockPlusPlatformInterface.instance;
  });

  /// Lets the queued platform calls — each one a `Future` — land before the
  /// recording is read.
  Future<void> settle(WidgetTester tester) => tester.pumpAndSettle();

  Future<void> setLifecycle(
    WidgetTester tester,
    AppLifecycleState state,
  ) async {
    tester.binding.handleAppLifecycleStateChanged(state);
    await settle(tester);
  }

  testWidgets('holds the screen awake from the moment it mounts', (
    tester,
  ) async {
    await tester.pumpWidget(
      const KeepScreenAwake(
        child: Directionality(
          textDirection: TextDirection.ltr,
          child: Text('reading'),
        ),
      ),
    );
    await settle(tester);

    expect(platform.requests, [true]);
    expect(await platform.enabled, isTrue);
    // The child is passed straight through — this widget adds behaviour, not
    // layout.
    expect(find.text('reading'), findsOneWidget);
  });

  testWidgets('pushing and popping screens never releases it', (tester) async {
    final navigator = GlobalKey<NavigatorState>();
    await tester.pumpWidget(
      KeepScreenAwake(
        child: MaterialApp(
          navigatorKey: navigator,
          home: const Text('the Mushaf'),
        ),
      ),
    );
    await settle(tester);

    for (final screen in ['Hadith', 'Adhkar', 'Sessions']) {
      unawaited(
        navigator.currentState!.push(
          MaterialPageRoute<void>(builder: (_) => Text(screen)),
        ),
      );
      await settle(tester);
      unawaited(
        navigator.currentState!.pushReplacement(
          MaterialPageRoute<void>(builder: (_) => Text('$screen 2')),
        ),
      );
      await settle(tester);
      navigator.currentState!.pop();
      await settle(tester);
    }

    expect(platform.requests, [true]);
    expect(await platform.enabled, isTrue);
  });

  testWidgets('a whole MaterialApp swapped beneath it leaves it held', (
    tester,
  ) async {
    // What QuranApp does at each first-launch stage.
    Widget stage(String name) => KeepScreenAwake(
      child: MaterialApp(key: ValueKey(name), home: Text(name)),
    );
    await tester.pumpWidget(stage('download'));
    await settle(tester);
    await tester.pumpWidget(stage('language'));
    await settle(tester);
    await tester.pumpWidget(stage('reader'));
    await settle(tester);

    expect(platform.requests, [true]);
  });

  testWidgets('leaving the foreground does not release it; returning '
      're-asserts it', (tester) async {
    await tester.pumpWidget(const KeepScreenAwake(child: SizedBox.shrink()));
    await settle(tester);

    // A permission dialog or the notification shade: still on screen.
    await setLifecycle(tester, AppLifecycleState.inactive);
    await setLifecycle(tester, AppLifecycleState.hidden);
    await setLifecycle(tester, AppLifecycleState.paused);
    expect(
      platform.requests,
      [true],
      reason: 'the window flag stops applying on its own once not visible',
    );

    await setLifecycle(tester, AppLifecycleState.hidden);
    await setLifecycle(tester, AppLifecycleState.inactive);
    await setLifecycle(tester, AppLifecycleState.resumed);
    expect(platform.requests, [true, true]);
    expect(await platform.enabled, isTrue);
  });

  testWidgets('releases it when the app itself goes', (tester) async {
    await tester.pumpWidget(const KeepScreenAwake(child: SizedBox.shrink()));
    await settle(tester);

    await tester.pumpWidget(const SizedBox.shrink());
    await settle(tester);

    expect(platform.requests, [true, false]);
    expect(await platform.enabled, isFalse);
  });

  testWidgets('a rotation leaves the lock alone', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(600, 800);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const KeepScreenAwake(child: SizedBox.expand()));
    await settle(tester);
    expect(platform.requests, [true]);

    tester.view.physicalSize = const Size(800, 600);
    await settle(tester);

    // Still held, and not re-requested.
    expect(platform.requests, [true]);
    expect(await platform.enabled, isTrue);
  });

  testWidgets('a platform with no wakelock does not take the app down', (
    tester,
  ) async {
    wakelockPlusPlatformInstance = _ThrowingWakelock();

    await tester.pumpWidget(
      const KeepScreenAwake(
        child: Directionality(
          textDirection: TextDirection.ltr,
          child: Text('reading'),
        ),
      ),
    );
    await settle(tester);

    expect(tester.takeException(), isNull);
    expect(find.text('reading'), findsOneWidget);
  });
}

/// A platform that refuses, the way an unregistered plugin does.
class _ThrowingWakelock extends WakelockPlusPlatformInterface {
  @override
  Future<void> toggle({required bool enable}) async =>
      throw UnimplementedError('no wakelock here');

  @override
  Future<bool> get enabled async => false;
}
