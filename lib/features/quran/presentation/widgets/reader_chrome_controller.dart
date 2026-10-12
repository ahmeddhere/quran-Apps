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
/// It owns two ways the chrome moves:
///
/// * an explicit [toggle] — a tap in the middle of the page;
/// * [onScrollDelta] — the page scrolling under the reader's thumb, where
///   travelling *down* the Mushaf hides the bars and travelling back up
///   returns them.
///
/// There is deliberately no auto-hide countdown: once [show] brings the bars
/// back, they stay up until the reader explicitly puts them away — the same
/// tap that revealed them — or scrolls them off. [holdOpen] is kept only as
/// the flag something actively using the bars (recitation playing, an Auto
/// Scroll session carrying the page onward) still sets, so a caller written
/// against "is something holding the chrome open" keeps working; with no
/// timer left to suspend, it no longer changes how the chrome behaves.
class ReaderChromeController extends ChangeNotifier {
  /// How far the page must travel in one direction before the bars answer.
  ///
  /// Without a threshold the chrome flickers on the jitter of a thumb held
  /// still on a scrolling page: a few pixels the other way is not a change of
  /// mind about which way the reader is going.
  static const double _directionThreshold = 12;

  bool _visible = true;

  /// Signed distance travelled since the last direction change, used to hold
  /// [onScrollDelta] to [_directionThreshold].
  double _travel = 0;

  bool get visible => _visible;

  /// True while something on screen is actively using the bars — see the
  /// class doc for why this is kept even though there is no countdown left
  /// for it to suspend.
  bool holdOpen = false;

  /// Brings the bars back. A no-op when they are already up, so the call
  /// sites that simply want to make sure they're visible — a page turning, a
  /// rotation — can call it freely.
  void show() {
    _travel = 0;
    if (_visible) return;
    _visible = true;
    notifyListeners();
  }

  /// Takes the bars out of frame now.
  void hide() {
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
}
