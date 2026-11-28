import 'dart:async';

import 'package:flutter/foundation.dart';

/// The one piece of state both of the reader's bars read: are they in frame?
///
/// Top bar and bottom nav are two widgets at opposite edges of the screen,
/// but they are one piece of chrome — a reader who dismisses the page's
/// furniture means all of it, and a touch that brings any of it back brings
/// the rest with it. So there is exactly one of these per reader, and both
/// bars listen to it.
///
/// The chrome runs on an idle timer once [enableAutoHide] is called:
///
/// * only a tap ([show]) brings hidden bars back — a swipe never does;
/// * while the bars are up, a finger down ([onPointerDown]) holds them up
///   for as long as it stays down, so a gesture never loses them midway;
/// * the last finger lifting ([onPointerUp]) starts an [autoHideDelay]
///   countdown, and the bars fade when it runs out.
///
/// [show] (playback starting, a rotation) also restarts the countdown, so
/// the bars never get stuck up. A countdown that runs out while the screen
/// says it cannot hide (an open search field) simply waits another round.
class ReaderChromeController extends ChangeNotifier {
  /// Idle time, after the last touch, before the bars fade away.
  static const Duration autoHideDelay = Duration(seconds: 5);

  bool _visible = true;
  bool get visible => _visible;

  /// Kept for callers that flag "something is using the bars" (recitation,
  /// Auto Scroll, search). The idle timer does not read it; screens that
  /// must keep the chrome pass a [enableAutoHide] `canHide` instead.
  bool holdOpen = false;

  Timer? _autoHideTimer;
  bool _autoHideEnabled = false;
  bool Function()? _canHide;
  int _pointersDown = 0;

  /// Turns the idle timer on and starts the first countdown. [canHide] is
  /// asked each time a countdown runs out.
  void enableAutoHide({bool Function()? canHide}) {
    _autoHideEnabled = true;
    _canHide = canHide;
    _restartAutoHide();
  }

  /// A finger landed somewhere on the screen. Never brings hidden bars back —
  /// a page swipe starts with this too, and a swipe must leave them hidden.
  /// Only a tap ([show]) reveals them. While they are up, a held finger
  /// pauses the countdown so they never vanish mid-gesture.
  void onPointerDown() {
    _pointersDown++;
    _cancelAutoHide();
  }

  /// A finger lifted (or its gesture was cancelled). Restarts the idle
  /// countdown if the bars are up; hidden bars stay hidden.
  void onPointerUp() {
    if (_pointersDown > 0) _pointersDown--;
    if (_pointersDown == 0 && _visible) _restartAutoHide();
  }

  /// Brings the bars back and restarts the idle countdown.
  void show() {
    _setVisible(true);
    _restartAutoHide();
  }

  /// Takes the bars out of frame now.
  void hide() {
    _cancelAutoHide();
    _setVisible(false);
  }

  void toggle() => _visible ? hide() : show();

  /// Kept for older call sites: with the idle timer on, touches already
  /// decide visibility, so page movement leaves the bars alone.
  void onScrollDelta(double delta) {}

  void _restartAutoHide() {
    _cancelAutoHide();
    if (!_autoHideEnabled || _pointersDown > 0) return;
    _autoHideTimer = Timer(autoHideDelay, () {
      _autoHideTimer = null;
      if (_pointersDown > 0) return;
      if (!(_canHide?.call() ?? true)) {
        _restartAutoHide();
        return;
      }
      _setVisible(false);
    });
  }

  void _cancelAutoHide() {
    _autoHideTimer?.cancel();
    _autoHideTimer = null;
  }

  void _setVisible(bool value) {
    if (_visible == value) return;
    _visible = value;
    notifyListeners();
  }

  @override
  void dispose() {
    _cancelAutoHide();
    super.dispose();
  }
}
