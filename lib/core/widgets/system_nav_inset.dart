import 'dart:math' as math;

import 'package:flutter/widgets.dart';

/// Keeps the whole app above the system navigation bar.
///
/// The app runs edge-to-edge, so without this every screen, bottom sheet and
/// dialog is laid out under the gesture/3-button bar and its lowest buttons
/// (a sheet's Save, a reader's controls) end up hidden behind it.
///
/// Mounted once in `MaterialApp.builder`, around the navigator, so every
/// route — sheets included — gets the same inset. The strip it leaves under
/// the bar is painted [color]. Inside, the bottom padding is consumed (inner
/// `SafeArea`s add nothing twice) and the keyboard inset is reduced by the
/// same amount so a `Scaffold` lifts for the keyboard by exactly its height.
class SystemNavInset extends StatelessWidget {
  const SystemNavInset({super.key, required this.color, required this.child});

  final Color color;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final inset = media.viewPadding.bottom;
    if (inset <= 0) return child;
    return ColoredBox(
      color: color,
      child: Padding(
        padding: EdgeInsets.only(bottom: inset),
        child: MediaQuery(
          data: media.copyWith(
            padding: media.padding.copyWith(bottom: 0),
            viewPadding: media.viewPadding.copyWith(bottom: 0),
            viewInsets: media.viewInsets.copyWith(
              bottom: math.max(0, media.viewInsets.bottom - inset),
            ),
            systemGestureInsets: media.systemGestureInsets.copyWith(
              bottom: math.max(0, media.systemGestureInsets.bottom - inset),
            ),
          ),
          child: child,
        ),
      ),
    );
  }
}
