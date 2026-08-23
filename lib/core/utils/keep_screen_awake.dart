import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

/// Holds the platform's screen wakelock for as long as its subtree is on
/// screen and the app is in the foreground.
///
/// Reading a Mushaf page is the one thing this app does where the screen can
/// be looked at for minutes without being touched, which is exactly what the
/// system's idle timer reads as "nobody is here" — so the display dims and
/// locks mid-ayah and the reader has to unlock the phone to carry on. Holding
/// the wakelock for the duration of the reader removes that.
///
/// It is a widget rather than a call in the reader's `initState`, so the
/// wakelock's lifetime *is* the reader's presence on screen: it is taken when
/// the reader is pushed and released when it is popped, including when the pop
/// is a back gesture or an exception unwinding the route, with nothing to
/// remember to pair up.
///
/// ### Rotation
/// Turning the device does not remount this widget — the reader's [State]
/// survives a rotation, and so does this one — so the
/// lock taken in portrait is the same lock still held in landscape. Nothing
/// here is re-requested, and there is no window between the two orientations
/// where the screen is free to sleep.
///
/// ### Leaving the app
/// The lock is dropped whenever the app stops being the resumed app and taken
/// again when it comes back, so backgrounding the reader never leaves another
/// app — or the lock screen — held awake by it.
class KeepScreenAwake extends StatefulWidget {
  final Widget child;

  const KeepScreenAwake({super.key, required this.child});

  @override
  State<KeepScreenAwake> createState() => _KeepScreenAwakeState();
}

class _KeepScreenAwakeState extends State<KeepScreenAwake>
    with WidgetsBindingObserver {
  /// Whether the screen should be held awake as of right now.
  bool _shouldHold = true;

  /// What the platform was last told, so a lifecycle change that does not
  /// actually change the answer costs nothing.
  bool _held = false;

  /// The platform calls run one after another rather than concurrently: each
  /// one is a `Future`, and a rotation or a fast app switch can ask for the
  /// opposite twice before the first has landed. Chaining them means the last
  /// request always wins, instead of the slowest.
  Future<void> _pending = Future<void>.value();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _sync();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    super.didChangeAppLifecycleState(state);
    // Only the resumed app holds the screen awake. Every other state —
    // inactive, hidden, paused, detached — means the reader is not what is
    // being looked at.
    _shouldHold = state == AppLifecycleState.resumed;
    _sync();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _shouldHold = false;
    // Nothing below touches the element, so the release is safe to let finish
    // after this State is gone.
    _sync();
    super.dispose();
  }

  void _sync() {
    _pending = _pending.then((_) async {
      final target = _shouldHold;
      if (target == _held) return;
      try {
        await WakelockPlus.toggle(enable: target);
        _held = target;
      } catch (error) {
        // A platform with no wakelock to give — or a plugin that is not
        // registered, as in a widget test — must not take the reader down
        // with it. The screen behaves as it did before; reading is unaffected.
      }
    });
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
