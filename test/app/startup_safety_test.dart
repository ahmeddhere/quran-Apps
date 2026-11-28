// Keeps app startup from ever hanging on a call that needs a screen.
//
// A media button (headset, car, Samsung's lock-screen music widget) can
// start the app with no activity. Android's Flutter embedding then drops
// calls that need one — system UI, permissions, wakelock, haptics — without
// replying, so awaiting one before runApp froze the app on a white screen
// (that was `await SystemChrome.setEnabledSystemUIMode` in main.dart).
//
// Also covers the StartupGuard safety net for causes not yet known.
import 'dart:io';

import 'package:fake_async/fake_async.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_app/app/startup_guard.dart';

/// The code that runs before `runApp`.
const _startupFiles = [
  'lib/main.dart',
  'lib/app/dependencies.dart',
  'lib/features/audio/data/quran_audio_handler.dart',
];

/// Calls that only answer with an activity attached — awaited, they hang a
/// headless start forever.
final _needsScreen = RegExp(
  r'await\s+(SystemChrome|SystemNavigator|HapticFeedback|Clipboard|'
  r'SystemSound|WakelockPlus|Geolocator|Permission\b|openAppSettings)'
  r'|\.request\(\s*\)',
);

void main() {
  test('startup awaits nothing that needs a screen', () {
    final problems = <String>[];
    for (final path in _startupFiles) {
      final lines = File(path).readAsLinesSync();
      for (var i = 0; i < lines.length; i++) {
        final line = lines[i];
        if (line.trimLeft().startsWith('//')) continue;
        if (_needsScreen.hasMatch(line)) {
          problems.add('$path:${i + 1}: ${line.trim()}');
        }
      }
    }
    expect(
      problems,
      isEmpty,
      reason:
          'These hang startup when the app is started without a screen '
          '(white screen). Call them without await, or after runApp:\n'
          '${problems.join('\n')}',
    );
  });

  group('StartupGuard', () {
    test('a normal startup shows nothing', () {
      fakeAsync((async) {
        final shown = <Widget>[];
        final guard = StartupGuard(show: shown.add, restart: () {})..begin();
        // A slow phone's normal launch: well past the old 3 s.
        async.elapse(const Duration(seconds: 8));
        guard.end();
        async.elapse(const Duration(minutes: 1));
        expect(shown, isEmpty);
        expect(guard.shown, isFalse);
      });
    });

    test('a slow startup shows the starting screen, then restart', () {
      fakeAsync((async) {
        final shown = <Widget>[];
        final guard = StartupGuard(show: shown.add, restart: () {})..begin();
        async.elapse(const Duration(seconds: 19));
        expect(shown, isEmpty);
        async.elapse(const Duration(seconds: 1));
        expect(shown, hasLength(1));
        final screen = shown.single as StartupPendingApp;
        expect(screen.stuck.value, isFalse, reason: 'a spinner at first');
        async.elapse(const Duration(seconds: 10));
        expect(screen.stuck.value, isTrue, reason: 'then the restart button');
        guard.end();
      });
    });

    testWidgets('the restart button restarts', (tester) async {
      var restarted = false;
      final stuck = ValueNotifier(false);
      await tester.pumpWidget(
        StartupPendingApp(stuck: stuck, onRestart: () => restarted = true),
      );
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(find.byType(IconButton), findsNothing);
      stuck.value = true;
      await tester.pump();
      await tester.tap(find.byType(IconButton));
      expect(restarted, isTrue);
    });
  });
}
