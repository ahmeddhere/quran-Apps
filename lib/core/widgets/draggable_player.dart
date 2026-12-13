import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

/// Lets a floating audio player — the Mushaf reader's (recitation and
/// Tafsiir), the Hadith reader's, the Adkar reader's — be dragged up the
/// screen, off whatever lines of text its resting spot covers.
///
/// Meant to fill the screen's Stack (`Positioned.fill`): only the player
/// itself takes hits, so the page underneath still gets every tap and swipe
/// around it. Its resting spot is [restBottom] from the bottom edge, where the
/// screen always drew it; a drag moves it from there, never below it (that is
/// where the bottom nav and study tools sit) and never above [minTop] (the
/// top bar's band). Sideways too, when the player is narrower than the space.
///
/// Built the way Subac's floating banner is: the drag only shifts a cached
/// layer, and a pan claims the gesture only after the finger has moved, so a
/// plain tap still reaches Play, Pause, Next and the rest.
///
/// Where it was left is kept per [positionKey] for the rest of the app's run,
/// so leaving the screen and coming back — or turning pages — finds it where
/// the reader put it.
class DraggablePlayer extends StatefulWidget {
  const DraggablePlayer({
    super.key,
    required this.positionKey,
    required this.restBottom,
    required this.child,
    this.minTop = 0,
  });

  /// Players sharing a key share a position.
  final String positionKey;

  /// The resting spot's distance from the bottom edge.
  final double restBottom;

  /// How close to the top edge the player may go.
  final double minTop;

  final Widget child;

  static final Map<String, Offset> _positions = {};

  /// Forgets every dragged position — for tests.
  @visibleForTesting
  static void resetPositions() => _positions.clear();

  @override
  State<DraggablePlayer> createState() => _DraggablePlayerState();
}

class _DraggablePlayerState extends State<DraggablePlayer> {
  final _playerKey = GlobalKey();

  /// A notifier, not `setState`: a drag frame only has to move the player's
  /// transform, never rebuild the layout around it.
  late final ValueNotifier<Offset> _drag = ValueNotifier(
    DraggablePlayer._positions[widget.positionKey] ?? Offset.zero,
  );

  /// The player's size, read after layout (never during build, which throws).
  Size? _size;

  @override
  void initState() {
    super.initState();
    // A position kept from an earlier visit is clamped to this screen once
    // the player's size is known.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _measure();
      if (_drag.value != Offset.zero) setState(() {});
    });
  }

  void _measure() {
    final size = _playerKey.currentContext?.size;
    if (size != null) _size = size;
  }

  Offset _clamp(Offset drag, BoxConstraints constraints) {
    final size = _size;
    if (size == null) return drag;
    final maxDx = ((constraints.maxWidth - size.width) / 2).clamp(
      0.0,
      double.infinity,
    );
    final maxUp =
        (constraints.maxHeight - widget.restBottom - size.height - widget.minTop)
            .clamp(0.0, double.infinity);
    return Offset(drag.dx.clamp(-maxDx, maxDx), drag.dy.clamp(-maxUp, 0.0));
  }

  @override
  void dispose() {
    _drag.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final player = Center(
          heightFactor: 1,
          child: GestureDetector(
            key: _playerKey,
            // Follows the finger from where it went down, rather than jumping
            // the touch slop's worth once the drag is recognised.
            dragStartBehavior: DragStartBehavior.down,
            onPanStart: (_) => _measure(),
            onPanUpdate: (details) {
              final next = _clamp(
                _clamp(_drag.value, constraints) + details.delta,
                constraints,
              );
              _drag.value = next;
              DraggablePlayer._positions[widget.positionKey] = next;
            },
            // Its own layer: moving the player just shifts a cached picture,
            // instead of repainting the page beneath every frame.
            child: RepaintBoundary(child: widget.child),
          ),
        );
        return Stack(
          children: [
            Positioned(
              left: 0,
              right: 0,
              bottom: widget.restBottom,
              child: ValueListenableBuilder<Offset>(
                valueListenable: _drag,
                builder: (context, drag, child) => Transform.translate(
                  offset: _clamp(drag, constraints),
                  child: child,
                ),
                child: player,
              ),
            ),
          ],
        );
      },
    );
  }
}
