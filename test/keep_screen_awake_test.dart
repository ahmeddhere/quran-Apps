// The screen wakelock the reader holds.
//
// The rule being checked throughout is that the lock's lifetime is exactly the
// widget's presence on screen, and nothing else: it is taken when the subtree
// mounts, dropped when it goes, dropped again whenever the app stops being the
// one in front, and — the case a reader actually meets — untouched by a
// rotation, which must not open a window where the screen is free to sleep.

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

  testWidgets('holds the screen awake while it is on screen', (tester) async {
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

  testWidgets('releases it once the subtree is gone', (tester) async {
    await tester.pumpWidget(const KeepScreenAwake(child: SizedBox.shrink()));
    await settle(tester);

    await tester.pumpWidget(const SizedBox.shrink());
    await settle(tester);

    expect(platform.requests, [true, false]);
    expect(await platform.enabled, isFalse);
  });

  testWidgets('releases it when the route is popped', (tester) async {
    final navigator = GlobalKey<NavigatorState>();
    await tester.pumpWidget(
      MaterialApp(
        navigatorKey: navigator,
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) =>
                    const KeepScreenAwake(child: Text('the reader')),
              ),
            ),
            child: const Text('open'),
          ),
        ),
      ),
    );

    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    expect(platform.requests, [true]);

    navigator.currentState!.pop();
    await tester.pumpAndSettle();
    expect(platform.requests, [true, false]);
  });

  testWidgets('drops it while the app is not in front, and takes it back', (
    tester,
  ) async {
    await tester.pumpWidget(const KeepScreenAwake(child: SizedBox.shrink()));
    await settle(tester);
    expect(platform.requests, [true]);

    await setLifecycle(tester, AppLifecycleState.paused);
    expect(
      platform.requests,
      [true, false],
      reason: 'a backgrounded reader must not hold anyone else awake',
    );

    await setLifecycle(tester, AppLifecycleState.resumed);
    expect(platform.requests, [true, false, true]);
    expect(await platform.enabled, isTrue);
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

    // Still held, and not re-requested: a released-then-retaken lock would be
    // a moment in landscape with the idle timer running again.
    expect(platform.requests, [true]);
    expect(await platform.enabled, isTrue);
  });

  testWidgets('a platform with no wakelock does not take the reader down', (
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
