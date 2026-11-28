import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/theme/app_palette.dart';

/// The safety net around app startup, so a startup that hangs can never
/// leave the reader looking at a frozen white screen.
///
/// Until `runApp(QuranApp)` the window shows the reader's blank paper
/// ([LaunchPaperApp]). Only if startup is not done within [showAfter] — far longer
/// than a normal launch takes, so in normal use it is never seen — does this
/// put up a plain navy "starting" screen with a spinner. If it is still not
/// done after [restartAfter] more, a restart button appears; it ends the
/// process, so the next open of the app starts from scratch.
///
/// Background: a media button can start the app with no screen, and a
/// startup step that needs a screen then never finishes (see `main.dart`).
/// That cause is fixed, and `test/app/startup_safety_test.dart` keeps such
/// steps out of startup — this covers any cause not yet known.
class StartupGuard {
  final Duration showAfter;
  final Duration restartAfter;

  /// Puts a widget on screen; `runApp` in the app, replaceable in tests.
  final void Function(Widget) show;

  /// Ends the process; `exit(0)` in the app, replaceable in tests.
  final VoidCallback restart;

  StartupGuard({
    // Was 3 s, which put the spinner up on most launches of a slow phone.
    this.showAfter = const Duration(seconds: 20),
    this.restartAfter = const Duration(seconds: 10),
    void Function(Widget)? show,
    VoidCallback? restart,
  }) : show = show ?? runApp,
       restart = restart ?? _exitProcess;

  final ValueNotifier<bool> _stuck = ValueNotifier(false);
  Timer? _showTimer;
  Timer? _stuckTimer;
  bool _done = false;

  /// Whether the "starting" screen was put up.
  bool get shown => _shown;
  bool _shown = false;

  /// Starts watching; call at the very start of `main`.
  void begin() {
    _showTimer = Timer(showAfter, () {
      if (_done) return;
      _shown = true;
      show(StartupPendingApp(stuck: _stuck, onRestart: restart));
      _stuckTimer = Timer(restartAfter, () {
        if (!_done) _stuck.value = true;
      });
    });
  }

  /// Whether [end] was called: the app itself is on screen.
  bool get isDone => _done;

  /// Startup is done; call just before `runApp(QuranApp)`.
  void end() {
    _done = true;
    _showTimer?.cancel();
    _stuckTimer?.cancel();
  }

  static void _exitProcess() => exit(0);
}

/// What shows from the first moment of startup until the app is ready: the
/// reader's own blank paper, in the theme the reader chose — so opening the
/// app goes straight from the system splash to the Mushaf's paper, and the
/// page's text lands on it, with no black or navy screen in between.
class LaunchPaperApp extends StatelessWidget {
  final bool dark;

  const LaunchPaperApp({super.key, required this.dark});

  @override
  Widget build(BuildContext context) {
    // Status bar icons the reader's own: dark on the light paper.
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: dark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark,
      child: ColoredBox(
        color: dark ? AppPalette.mushafPageNight : AppPalette.mushafPage,
      ),
    );
  }
}

/// What shows while startup is slow: the app's navy frame and a spinner —
/// then, if startup seems stuck, a restart button in place of the spinner.
class StartupPendingApp extends StatelessWidget {
  final ValueListenable<bool> stuck;
  final VoidCallback onRestart;

  const StartupPendingApp({
    super.key,
    required this.stuck,
    required this.onRestart,
  });

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      home: Scaffold(
        backgroundColor: AppPalette.navy,
        body: Center(
          child: ValueListenableBuilder<bool>(
            valueListenable: stuck,
            builder: (context, isStuck, _) => isStuck
                ? IconButton(
                    // No translations exist yet at this point in startup;
                    // the icon speaks for itself.
                    tooltip: 'Restart',
                    iconSize: 40,
                    color: AppPalette.white,
                    onPressed: onRestart,
                    icon: const Icon(Icons.refresh_rounded),
                  )
                : const CircularProgressIndicator(color: AppPalette.white),
          ),
        ),
      ),
    );
  }
}
