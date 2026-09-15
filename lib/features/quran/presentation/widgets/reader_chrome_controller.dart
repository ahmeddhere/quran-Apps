import 'dart:async';

import 'package:flutter/foundation.dart';

/// The one piece of state both of the reader's bars read: are they in frame?
///
/// Top bar and bottom nav are two widgets at opposite edges of the screen,
/// but they are one piece of chrome — a reader who dismisses the page's
/// furniture means all of it, and a tap that brings any of it back brings the
/// rest with it. Giving them a flag each is how they drift apart; giving them
/// a controller each is how they drift apart with extra steps. So there is
/// exactly one of these per reader, and both bars listen to it.
///
/// It owns three ways the chrome moves:
///
/// * an explicit [toggle] — a tap in the middle of the page;
/// * [onScrollDelta] — the page scrolling under the reader's thumb, where
///   travelling *down* the Mushaf hides the bars and travelling back up
///   returns them;
/// * the [autoHideDelay] countdown [show] arms, which takes the bars away
///   again once the reader has had time to look at them.
///
/// [holdOpen] suspends only the countdown. Something actively using the bars
/// — recitation playing, an Auto Scroll session carrying the page onward —
/// must not have them time out underneath it, but the reader can still put
/// them away by hand.
class ReaderChromeController extends ChangeNotifier {
  /// How long the bars stay up after something brings them back. Long enough
  /// to read the Surah name, short enough to get out of the page's way.
  static const Duration autoHideDelay = Duration(seconds: 3);

  /// How far the page must travel in one direction before the bars answer.
  ///
  /// Without a threshold the chrome flickers on the jitter of a thumb held
  /// still on a scrolling page: a few pixels the other way is not a change of
  /// mind about which way the reader is going.
  static const double _directionThreshold = 12;

  bool _visible = true;
  bool _holdOpen = false;
  Timer? _hideTimer;

  /// Signed distance travelled since the last direction change, used to hold
  /// [onScrollDelta] to [_directionThreshold].
  double _travel = 0;

  bool get visible => _visible;

  /// True while something on screen is actively using the bars and the
  /// auto-hide countdown must not run. Setting it cancels a countdown already
  /// in flight; clearing it re-arms one if the bars are up.
  bool get holdOpen => _holdOpen;

  set holdOpen(bool value) {
    if (_holdOpen == value) return;
    _holdOpen = value;
    if (value) {
      _hideTimer?.cancel();
    } else if (_visible) {
      _armHideTimer();
    }
  }

  /// Brings the bars back and restarts the countdown. A no-op beyond
  /// re-arming the timer when they are already up, so the call sites that
  /// simply want to keep them alive — a page turning, a rotation — can call
  /// it freely.
  void show() {
    _travel = 0;
    _armHideTimer();
    if (_visible) return;
    _visible = true;
    notifyListeners();
  }

  /// Takes the bars out of frame now. Ignores [holdOpen]: that guard is only
  /// about the timer taking them away unasked, never about the reader
  /// choosing to.
  void hide() {
    _hideTimer?.cancel();
    _travel = 0;
    if (!_visible) return;
    _visible = false;
    notifyListeners();
  }

  /// A single tap in the middle of the page.
  void toggle() => _visible ? hide() : show();

  /// The page moved by [delta] logical pixels, positive when travelling
  /// forward (down) through the Mushaf.
  ///
  /// Reversing direction restarts the measurement, so the bars answer the
  /// direction the reader is *now* going rather than the sum of the gesture.
  void onScrollDelta(double delta) {
    if (delta == 0) return;
    if (!_travel.isNegative == !delta.isNegative) {
      _travel += delta;
    } else {
      _travel = delta;
    }
    if (_travel >= _directionThreshold) {
      hide();
    } else if (_travel <= -_directionThreshold) {
      show();
    }
  }

  void _armHideTimer() {
    _hideTimer?.cancel();
    if (_holdOpen) return;
    _hideTimer = Timer(autoHideDelay, () {
      if (!_visible) return;
      _visible = false;
      notifyListeners();
    });
  }

  @override
  void dispose() {
    _hideTimer?.cancel();
    super.dispose();
  }
}
