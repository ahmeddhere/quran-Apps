import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:provider/provider.dart';

import 'theme_provider.dart';

/// Turns a light/dark switch into a circle of the new theme spreading out
/// from the finger that asked for it, rather than every colour easing at once.
///
/// When [ThemeProvider] changes, the frame still on screen — the old theme —
/// is taken as a picture and laid over the app, and a growing hole is cut in
/// it, centred on the last touch, until nothing of it is left. Underneath, the
/// app has already switched outright, so whatever the hole shows is the new
/// theme. Nothing that switches the theme has to know about any of this.
///
/// Skipped when the platform asks for reduced motion: the theme then simply
/// snaps.
class ThemeReveal extends StatefulWidget {
  final Widget child;

  const ThemeReveal({super.key, required this.child});

  /// Long enough to read as one sweep across a phone, short enough that the
  /// page under it is back to itself before the reader looks for it.
  static const Duration duration = Duration(milliseconds: 500);

  /// The old frame laid over the app while a reveal runs.
  @visibleForTesting
  static const Key overlayKey = ValueKey('theme_reveal_overlay');

  @override
  State<ThemeReveal> createState() => _ThemeRevealState();
}

class _ThemeRevealState extends State<ThemeReveal>
    with SingleTickerProviderStateMixin {
  final _boundary = GlobalKey();
  late final AnimationController _controller;
  late final Animation<double> _progress;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: ThemeReveal.duration,
    );
    _progress = CurvedAnimation(
      parent: _controller,
      curve: Curves.easeInOutCubic,
    );
  }

  ThemeProvider? _theme;
  ThemeMode? _mode;

  /// Where the last touch came down — the switch or button that was just
  /// tapped, by the time the theme changes.
  Offset? _origin;
  ui.Image? _snapshot;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final theme = context.read<ThemeProvider>();
    if (identical(theme, _theme)) return;
    _theme?.removeListener(_onThemeChanged);
    _theme = theme..addListener(_onThemeChanged);
    _mode = theme.themeMode;
  }

  @override
  void dispose() {
    _theme?.removeListener(_onThemeChanged);
    _controller.dispose();
    _snapshot?.dispose();
    super.dispose();
  }

  void _onThemeChanged() {
    final mode = _theme!.themeMode;
    if (mode == _mode) return;
    _mode = mode;
    // Read off the platform: this sits above MaterialApp, so no MediaQuery.
    if (View.of(
      context,
    ).platformDispatcher.accessibilityFeatures.disableAnimations) {
      return;
    }

    // Runs from the notify itself, before anything rebuilds — so the frame
    // the boundary last painted is still the old theme.
    final boundary =
        _boundary.currentContext?.findRenderObject()
            as _RenderSnapshotBoundary?;
    final image = boundary?.lastFrame(View.of(context).devicePixelRatio);
    if (image == null) return;

    setState(() => _snapshot = image);
    _controller.forward(from: 0).whenCompleteOrCancel(() {
      if (mounted && identical(_snapshot, image)) {
        setState(() => _snapshot = null);
      }
      image.dispose();
    });
  }

  @override
  Widget build(BuildContext context) {
    final snapshot = _snapshot;
    return Listener(
      behavior: HitTestBehavior.translucent,
      onPointerDown: (event) => _origin = event.localPosition,
      child: Stack(
        textDirection: TextDirection.ltr,
        children: [
          _SnapshotBoundary(key: _boundary, child: widget.child),
          if (snapshot != null)
            Positioned.fill(
              key: ThemeReveal.overlayKey,
              child: IgnorePointer(
                child: AnimatedBuilder(
                  animation: _progress,
                  builder: (context, _) => CustomPaint(
                    painter: _RevealPainter(
                      image: snapshot,
                      origin: _origin,
                      progress: _progress.value,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// The old frame with a circle cut out of it, [progress] of the way to
/// covering the screen from [origin] (the centre when there was no touch).
class _RevealPainter extends CustomPainter {
  final ui.Image image;
  final Offset? origin;
  final double progress;

  const _RevealPainter({
    required this.image,
    required this.origin,
    required this.progress,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final bounds = Offset.zero & size;
    final center = origin ?? bounds.center;
    // Far enough to reach the corner furthest from the touch.
    final reach = [
      bounds.topLeft,
      bounds.topRight,
      bounds.bottomLeft,
      bounds.bottomRight,
    ].map((corner) => (corner - center).distance).reduce(math.max);

    canvas.clipPath(
      Path()
        ..fillType = PathFillType.evenOdd
        ..addRect(bounds)
        ..addOval(Rect.fromCircle(center: center, radius: reach * progress)),
    );
    paintImage(canvas: canvas, rect: bounds, image: image, fit: BoxFit.fill);
  }

  @override
  bool shouldRepaint(_RevealPainter old) =>
      old.progress != progress ||
      !identical(old.image, image) ||
      old.origin != origin;
}

class _SnapshotBoundary extends SingleChildRenderObjectWidget {
  const _SnapshotBoundary({super.key, super.child});

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderSnapshotBoundary();
}

/// A repaint boundary that can hand over the frame it last painted, even
/// when something inside has since asked to repaint — exactly the moment
/// a theme switch is tapped.
class _RenderSnapshotBoundary extends RenderRepaintBoundary {
  ui.Image? lastFrame(double pixelRatio) {
    final painted = layer;
    if (painted is! OffsetLayer || !hasSize) return null;
    try {
      return painted.toImageSync(Offset.zero & size, pixelRatio: pixelRatio);
    } on Object {
      return null;
    }
  }
}
