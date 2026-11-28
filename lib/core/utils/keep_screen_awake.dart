import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

/// Holds the screen awake for the whole app, for as long as it is open.
///
/// Mounted exactly once, in `QuranApp`, *above* the `MaterialApp` — so it
/// outlives every route and every first-launch stage (download → language →
/// permissions → reader), each of which swaps the `MaterialApp` out wholesale.
/// No screen holds or releases the lock itself.
///
/// ### Why one holder and not one per screen
/// The platform has a single lock — on Android `FLAG_KEEP_SCREEN_ON` on the
/// activity's window, on iOS `isIdleTimerDisabled` — but per-screen holders
/// each kept their own idea of whether it was held. Whichever was disposed
/// last won: popping the Hadith reader back to the Mushaf released the lock
/// the Mushaf still believed it had, and on first launch the download screen's
/// release left the language and permission steps with none at all. That was
/// the "screen turns off only the first time" bug.
///
/// ### Before the first frame
/// `MainActivity.onCreate` sets the same window flag natively, so on Android
/// the screen is held from the moment the activity exists — before Dart has
/// run — and this widget only has to keep it that way.
///
/// ### Leaving the app
/// Nothing is released on `inactive`, `hidden` or `paused`. Both platform
/// locks are scoped to the app's own window: they stop applying the moment it
/// is no longer in front, so a backgrounded app never holds the device awake.
/// Releasing on `inactive` was actively harmful — that is the state under a
/// system permission dialog or a pulled-down notification shade, when the app
/// is still on screen. On every return to `resumed` the lock is re-asserted,
/// which covers an activity recreated while the engine lived on.
///
/// ### Rotation
/// A rotation remounts nothing above the navigator and changes no lifecycle
/// state, so the lock is not re-requested and there is no moment in either
/// orientation where the idle timer runs.
class KeepScreenAwake extends StatefulWidget {
  final Widget child;

  const KeepScreenAwake({super.key, required this.child});

  @override
  State<KeepScreenAwake> createState() => _KeepScreenAwakeState();
}

class _KeepScreenAwakeState extends State<KeepScreenAwake>
    with WidgetsBindingObserver {
  /// The platform calls run one after another rather than concurrently, so a
  /// fast app switch ends on the last request rather than the slowest.
  Future<void> _pending = Future<void>.value();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _request(true);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    super.didChangeAppLifecycleState(state);
    if (state == AppLifecycleState.resumed) _request(true);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    // Only reached when the app itself is torn down (or a test unmounts it).
    // Nothing below touches the element, so it is safe to finish after this
    // State is gone.
    _request(false);
    super.dispose();
  }

  void _request(bool enable) {
    _pending = _pending.then((_) async {
      try {
        await WakelockPlus.toggle(enable: enable);
      } catch (error) {
        // A platform with no wakelock to give — or a plugin that is not
        // registered, as in a widget test — must not take the app down with
        // it. The screen behaves as it did before; nothing else is affected.
      }
    });
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
