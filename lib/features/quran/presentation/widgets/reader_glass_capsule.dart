import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';

import '../../../../core/theme/reader_chrome_tokens.dart';

/// The frosted pane both of the reader's floating bars are built on — the
/// top bar's and [ReaderBottomNav]'s alike, so the two read as one sheet cut
/// in half by the page rather than as two separately designed bars that
/// happen to share a palette.
///
/// Three layers, in the order they have to be built: the drop shadow lives
/// *outside* the clip, because a shadow drawn inside its own clip is a shadow
/// nobody ever sees; the blur reads whatever the Mushaf put on screen behind
/// it; and the translucent paper over that is what gives the glyphs on top
/// something to hold contrast against.
class ReaderGlassCapsule extends StatelessWidget {
  final ReaderChromeColors colors;

  /// The capsule's own height — top and bottom differ (the bottom one also
  /// carries a label under every icon), so the radius each derives from
  /// (`height / 2`, true semicircular ends) differs with it.
  final double height;

  final Widget child;

  const ReaderGlassCapsule({
    super.key,
    required this.colors,
    required this.height,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(height / 2);

    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: radius,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.10),
            blurRadius: 24,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: radius,
        child: BackdropFilter(
          filter: ImageFilter.blur(
            sigmaX: ReaderChromeSizes.capsuleBlur,
            sigmaY: ReaderChromeSizes.capsuleBlur,
          ),
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: colors.surface.withValues(
                alpha: ReaderChromeSizes.capsuleOpacity,
              ),
              borderRadius: radius,
              border: Border.all(color: colors.capsuleBorder),
            ),
            child: SizedBox(height: height, child: child),
          ),
        ),
      ),
    );
  }
}
