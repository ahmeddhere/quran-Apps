import 'dart:async';

import 'package:flutter/widgets.dart';

import 'volume_key_channel.dart';

/// Claims the device's volume keys for page turning while [enabled] is true
/// and the app is in the foreground, releasing them the rest of the time.
///
/// Modelled on `KeepScreenAwake`: a widget rather than a call in the reader's
/// `initState`, so the claim's lifetime is exactly this subtree's presence on
/// screen, with nothing to remember to pair up on the way out — including
/// when the pop is a back gesture or an exception unwinding the route.
///
/// ### Leaving the app
/// The claim is dropped whenever the app stops being the resumed app and
/// taken again when it comes back. Otherwise a reader who backgrounds the
/// Mushaf mid-session — to answer a call, to check another app — would find
/// their hardware volume buttons silently doing nothing anywhere else on the
/// phone until they returned here.
class VolumeKeyNavigation extends StatefulWidget {
  final bool enabled;
  final VoidCallback onVolumeUp;
  final VoidCallback onVolumeDown;
  final Widget child;

  const VolumeKeyNavigation({
    super.key,
    required this.enabled,
    required this.onVolumeUp,
    required this.onVolumeDown,
    required this.child,
  });

  @override
  State<VolumeKeyNavigation> createState() => _VolumeKeyNavigationState();
}

class _VolumeKeyNavigationState extends State<VolumeKeyNavigation>
    with WidgetsBindingObserver {
  StreamSubscription<VolumeKeyDirection>? _subscription;

  /// What the platform was last told, so a rebuild or a lifecycle change
  /// that does not actually change the answer costs nothing.
  bool _claimed = false;

  /// The platform calls run one after another rather than concurrently, the
  /// same reasoning as `KeepScreenAwake._pending`: a rotation or a fast app
  /// switch can ask for the opposite twice before the first has landed, and
  /// chaining means the last request always wins.
  Future<void> _pending = Future<void>.value();

  bool get _shouldClaim =>
      widget.enabled &&
      WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _subscription = VolumeKeyChannel.instance.onPress.listen(_onPress);
    _sync();
  }

  @override
  void didUpdateWidget(covariant VolumeKeyNavigation oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.enabled != widget.enabled) _sync();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    super.didChangeAppLifecycleState(state);
    _sync();
  }

  void _onPress(VolumeKeyDirection direction) {
    switch (direction) {
      case VolumeKeyDirection.up:
        widget.onVolumeUp();
      case VolumeKeyDirection.down:
        widget.onVolumeDown();
    }
  }

  void _sync() {
    _pending = _pending.then((_) async {
      final target = _shouldClaim;
      if (target == _claimed) return;
      await VolumeKeyChannel.instance.setEnabled(enabled: target);
      _claimed = target;
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _subscription?.cancel();
    // Routed through the same chain as every other request rather than
    // called directly, so a release queued behind an in-flight claim cannot
    // run out of order and leave the keys claimed after this State is gone.
    // Nothing below touches the element, so letting it finish after
    // `dispose` returns is safe — the same reasoning as
    // `KeepScreenAwake.dispose`.
    _pending = _pending.then(
      (_) => VolumeKeyChannel.instance.setEnabled(enabled: false),
    );
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
