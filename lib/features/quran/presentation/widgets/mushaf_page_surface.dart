import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';

/// The reader's place inside one Mushaf page.
///
/// Both axes are held as a *fraction of the travel available* rather than as a
/// pixel offset: 0 is the top of the page (or its left edge), 1 is the bottom
/// (or its right edge), and the pixels are worked out from whichever window the
/// page happens to be in at the time.
///
/// That unit is the whole reason a rotation can keep the reader exactly where
/// they were. A pixel offset means something different the moment the window
/// changes shape — 400px down a page is halfway in portrait and a fifth of the
/// way in landscape — so it would have to be converted, against the *old*
/// layout, before the new one could use it. A fraction needs no conversion at
/// all: it is already the answer, and the new layout simply resolves it against
/// its own extent.
///
/// [progress] is stated as a fraction rather than a pixel offset for the same
/// reason a rotation cannot disturb it: the number means the same thing
/// whichever window the page is currently laid out in.
class MushafPagePosition extends ChangeNotifier {
  MushafPagePosition({double progress = 0, double cross = centred})
    : _progress = progress.clamp(0.0, 1.0),
      _cross = cross.clamp(0.0, 1.0);

  /// Where [cross] sits before the reader has panned: a page zoomed in past the
  /// width of the window opens on its middle, the way a magnifier laid on a
  /// sheet of paper starts over the middle of it.
  static const double centred = 0.5;

  double _progress;
  double _cross;

  /// 0 → 1 down the page, over whatever vertical travel the window leaves.
  ///
  /// Meaningless but harmless while the whole page fits — the portrait case,
  /// where there is no travel to be a fraction of. It is kept rather than
  /// zeroed, so a reader who rotates to portrait and back finds the page where
  /// they left it.
  double get progress => _progress;

  set progress(double value) {
    final next = value.clamp(0.0, 1.0);
    if (next == _progress) return;
    _progress = next;
    notifyListeners();
  }

  /// 0 → 1 across the page, and only meaningful while it is zoomed in past the
  /// width of the window.
  double get cross => _cross;

  set cross(double value) {
    final next = value.clamp(0.0, 1.0);
    if (next == _cross) return;
    _cross = next;
    notifyListeners();
  }

  /// Moves both axes on one notification.
  ///
  /// A pinch moves the page in both directions at once; setting the two
  /// separately would rebuild the page twice per frame and, worse, paint it once
  /// in a state it was never actually in.
  void moveTo({double? progress, double? cross}) {
    final nextProgress = (progress ?? _progress).clamp(0.0, 1.0);
    final nextCross = (cross ?? _cross).clamp(0.0, 1.0);
    if (nextProgress == _progress && nextCross == _cross) return;
    _progress = nextProgress;
    _cross = nextCross;
    notifyListeners();
  }
}

/// One Mushaf page inside the window its margins leave it: the scan, the zoom it
/// is drawn at, and the reader travelling over it.
///
/// The window is the box this widget is handed. The *page* inside it is laid out
/// from [aspectRatio] at the current zoom and is free to be taller than the
/// window — and, zoomed in, wider than it. What falls outside is clipped, and
/// the reader moves over it by dragging or by pinching.
///
/// ### Why not a Scrollable
/// A [Scrollable] holds its position in pixels and, when the viewport changes
/// under it, keeps those pixels and clamps them. On a rotation that is exactly
/// the wrong answer, and correcting it afterwards costs a frame at the wrong
/// offset — the jump this whole widget exists to avoid. Here the offset is
/// *derived*, in `build`, from a fraction that a rotation does not touch, so the
/// first frame after the layout change is already right. Two nested scrollables
/// would also have to be fought over horizontally with the [PageView] turning
/// the leaves.
///
/// ### Zoom
/// [zoom] is shared by every page, and is stated as a multiple of the *window's*
/// width: 1.0 draws the page exactly as wide as the window. That unit is what
/// carries a reader's zoom through a rotation intact — it says how much of the
/// page's width they chose to have on screen, where an absolute size would mean
/// something different the moment the window changed shape.
///
/// A null [zoom] means the reader has not chosen one, and each shape of window
/// takes its own default: portrait shows the page whole, landscape fits its
/// width, so the script is never shrunk to an unreadable band across the
/// middle of a short viewport.
class MushafPageSurface extends StatefulWidget {
  /// Where in this page the reader is.
  ///
  /// Owned by the reader rather than by this widget, so it outlives the page
  /// being scrolled off screen.
  final MushafPagePosition position;

  /// The zoom every page in the Mushaf shares, so the reader sets their reading
  /// size once rather than per page. Null until they pinch.
  final ValueNotifier<double?> zoom;

  /// Page width ÷ page height for the scan [child] draws.
  final double aspectRatio;

  /// The reader has put a finger on the page.
  final VoidCallback? onInteractionStart;

  /// The reader has taken their finger off, and the page has come to rest at
  /// the given [MushafPagePosition.progress].
  final ValueChanged<double>? onInteractionEnd;

  /// The reader has held a finger still on the page long enough to count as a
  /// long press, reported as a 0..1 fraction of the *content* — the same unit
  /// [MushafPagePosition] itself uses — so the caller never has to know the
  /// zoom or scroll offset the page happens to be at to make sense of where
  /// it landed.
  ///
  /// Null by default and registered only when given: a page surface used
  /// without it costs nothing extra in the gesture arena.
  final ValueChanged<Offset>? onLongPressAt;

  /// The reader tapped the page — a genuine tap, not a long press — reported
  /// in the same 0..1 content fraction as [onLongPressAt]. Null by default
  /// and registered only when given, for the same reason [onLongPressAt] is.
  final ValueChanged<Offset>? onTapAt;

  /// Width, in logical pixels from either edge of the *window*, that
  /// [onTapAt] ignores — the strip a caller's own edge-tap zone (turning
  /// pages) already owns. See [_AyahTapGestureRecognizer] for why this is
  /// an exclusion rather than a second recognizer racing that zone's own.
  final double tapExclusionWidth;

  /// The scan, laid out at the page's full size — which is generally larger
  /// than the window it is seen through.
  final Widget child;

  const MushafPageSurface({
    super.key,
    required this.position,
    required this.zoom,
    required this.aspectRatio,
    required this.child,
    this.onInteractionStart,
    this.onInteractionEnd,
    this.onLongPressAt,
    this.onTapAt,
    this.tapExclusionWidth = 0,
  });

  @override
  State<MushafPageSurface> createState() => _MushafPageSurfaceState();
}

class _MushafPageSurfaceState extends State<MushafPageSurface>
    with SingleTickerProviderStateMixin {
  /// The most the reader can magnify a page.
  ///
  /// Three window-widths: past that the 1300px scan has no more detail to give
  /// and the script only gets softer, so the ceiling is where the picture stops
  /// improving rather than an arbitrary round number.
  static const double _maxZoom = 3;

  /// Below this the flick was a drag that happened to end while moving, and
  /// carrying it on would read as the page slipping out of the reader's hand.
  static const double _minFlingVelocity = 50;

  /// How much of the window a screen-reader scroll action travels — a little
  /// less than a full window, so a line or two carries over and the reader can
  /// see where they came from.
  static const double _semanticStepFraction = 0.8;

  /// Inertia after a flick. Unbounded because a scroll simulation runs in
  /// pixels, which is not a 0..1 range.
  ///
  /// Built in [initState] rather than as a `late final` initialiser: a page the
  /// reader never touches would otherwise have its controller created for the
  /// first time by `dispose()` reaching for it, and building a ticker there means
  /// looking up [TickerMode] on an element that has already been deactivated.
  late final AnimationController _fling;

  /// The layout the gesture handlers below are working against. Written in
  /// `build` because that is the only place it is known; a rotation or a zoom
  /// rebuilds and the handlers pick up the new one.
  late _PageMetrics _metrics;

  Axis _flingAxis = Axis.vertical;
  double _flingExtent = 0;

  /// The page as it stood when the current pinch began. Every update is
  /// resolved against this rather than against the previous frame, so a long
  /// pinch cannot accumulate rounding drift.
  _PinchAnchor? _pinch;

  /// True between [onInteractionStart] and [onInteractionEnd], so neither is
  /// ever reported twice.
  bool _interacting = false;

  /// Bumped on every new gesture, so a fling cancelled by the *next* gesture
  /// cannot report the end of an interaction that gesture has just begun.
  int _gesture = 0;

  @override
  void initState() {
    super.initState();
    _fling = AnimationController.unbounded(vsync: this)
      ..addListener(_onFlingTick);
  }

  @override
  void dispose() {
    _fling.dispose();
    super.dispose();
  }

  // ---- interaction bookkeeping --------------------------------------------

  void _beginInteraction() {
    _gesture++;
    _fling.stop();
    if (_interacting) return;
    _interacting = true;
    widget.onInteractionStart?.call();
  }

  void _endInteraction([int? forGesture]) {
    if (forGesture != null && forGesture != _gesture) return;
    if (!_interacting) return;
    _interacting = false;
    widget.onInteractionEnd?.call(widget.position.progress);
  }

  // ---- dragging -----------------------------------------------------------

  void _dragBy({double dy = 0, double dx = 0}) {
    final metrics = _metrics;
    widget.position.moveTo(
      progress: metrics.verticalExtent > 0
          ? widget.position.progress - dy / metrics.verticalExtent
          : null,
      cross: metrics.horizontalExtent > 0
          ? widget.position.cross - dx / metrics.horizontalExtent
          : null,
    );
  }

  /// A mouse wheel or a trackpad scroll — the desktop and web builds, where the
  /// page would otherwise be travelled only by dragging it.
  ///
  /// Registered with the [PointerSignalResolver] rather than acted on outright,
  /// so the [PageView] behind cannot also claim the same notch. It is reported as
  /// an interaction that begins and ends at once: a notch is the reader moving the
  /// page, so a running session has to be brought to where they left it, but there
  /// is nothing to hold on to in between.
  void _onPointerSignal(PointerSignalEvent event) {
    if (event is! PointerScrollEvent) return;
    if (_metrics.verticalExtent <= 0) return;

    GestureBinding.instance.pointerSignalResolver.register(event, (signal) {
      _fling.stop();
      _dragBy(dy: -(signal as PointerScrollEvent).scrollDelta.dy);
      widget.onInteractionEnd?.call(widget.position.progress);
    });
  }

  void _flingFrom(double velocity, Axis axis) {
    final metrics = _metrics;
    final extent = axis == Axis.vertical
        ? metrics.verticalExtent
        : metrics.horizontalExtent;

    if (extent <= 0 || velocity.abs() < _minFlingVelocity) {
      _endInteraction();
      return;
    }

    _flingAxis = axis;
    _flingExtent = extent;
    final pixels =
        (axis == Axis.vertical
            ? widget.position.progress
            : widget.position.cross) *
        extent;

    // Negated: a finger travelling up the screen carries the reader *down* the
    // page. Android's own scroll friction, so a flick here decays exactly as it
    // does in every list in the app.
    final gesture = _gesture;
    _fling
        .animateWith(
          ClampingScrollSimulation(position: pixels, velocity: -velocity),
        )
        .whenCompleteOrCancel(() => _endInteraction(gesture));
  }

  void _onFlingTick() {
    final extent = _flingExtent;
    if (extent <= 0) {
      _fling.stop();
      return;
    }

    final pixels = _fling.value;
    final held = pixels.clamp(0.0, extent);
    if (_flingAxis == Axis.vertical) {
      widget.position.progress = held / extent;
    } else {
      widget.position.cross = held / extent;
    }

    // The edge of the page ends the flick rather than letting the simulation
    // run on invisibly and report its end seconds later.
    if (pixels != held) _fling.stop();
  }

  // ---- pinching -----------------------------------------------------------

  void _onPinchStart(ScaleStartDetails details) {
    _beginInteraction();
    _pinch = _PinchAnchor(
      zoom: _metrics.zoom,
      content: _metrics.contentPointAt(
        details.localFocalPoint,
        widget.position,
      ),
    );
  }

  void _onPinchUpdate(ScaleUpdateDetails details) {
    final anchor = _pinch;
    // One finger left of a pinch reports a span of zero, which would read as a
    // request to zoom all the way out; the page holds still until the second
    // finger is back or the gesture ends.
    if (anchor == null || details.pointerCount < 2) return;

    final metrics = _metrics;
    final zoom = (anchor.zoom * details.scale).clamp(
      metrics.minZoom,
      metrics.maxZoom,
    );
    final zoomed = metrics.at(zoom, widget.aspectRatio);
    final focal = details.localFocalPoint;

    // The point of the page that was under the fingers stays under them, so the
    // page grows around the reader's grip instead of around its own top-left
    // corner. Two-finger panning falls out of the same line, the focal point
    // having moved.
    widget.zoom.value = zoom;
    widget.position.moveTo(
      progress: zoomed.verticalExtent > 0
          ? (anchor.content.dy * zoomed.contentHeight - focal.dy) /
                zoomed.verticalExtent
          : null,
      cross: zoomed.horizontalExtent > 0
          ? (anchor.content.dx * zoomed.contentWidth - focal.dx) /
                zoomed.horizontalExtent
          : null,
    );
  }

  void _onPinchEnd(ScaleEndDetails details) {
    _pinch = null;
    _endInteraction();
  }

  // ---- long press -----------------------------------------------------

  void _onLongPressStart(LongPressStartDetails details) {
    widget.onLongPressAt?.call(
      _metrics.contentPointAt(details.localPosition, widget.position),
    );
  }

  // ---- tap ------------------------------------------------------------

  void _onTapUp(TapUpDetails details) {
    widget.onTapAt?.call(
      _metrics.contentPointAt(details.localPosition, widget.position),
    );
  }

  // ---- assistive scrolling ------------------------------------------------

  /// Moves a window-ful down (or up) the page, for a screen reader's scroll
  /// action: without this the only way through a page taller than the window
  /// would be to drag it, which is not a gesture assistive technology offers.
  void _stepBy(double windows) {
    final metrics = _metrics;
    if (metrics.verticalExtent <= 0) return;
    final step =
        metrics.window.height * _semanticStepFraction / metrics.verticalExtent;
    widget.position.progress += step * windows;
  }

  // ---- build --------------------------------------------------------------

  Map<Type, GestureRecognizerFactory> _gestures(_PageMetrics metrics) {
    return <Type, GestureRecognizerFactory>{
      // Always available: a pinch is the one gesture nothing else here wants,
      // and it is how the reader gets out of a zoom as well as into one.
      _PinchGestureRecognizer:
          GestureRecognizerFactoryWithHandlers<_PinchGestureRecognizer>(
            () => _PinchGestureRecognizer(debugOwner: this),
            (instance) => instance
              ..onStart = _onPinchStart
              ..onUpdate = _onPinchUpdate
              ..onEnd = _onPinchEnd,
          ),
      // Only while there is somewhere to go. A recognizer that claims drags it
      // cannot act on would swallow them from the PageView behind it — which is
      // exactly what happens in portrait, where the page is shown whole.
      if (metrics.verticalExtent > 0)
        VerticalDragGestureRecognizer:
            GestureRecognizerFactoryWithHandlers<VerticalDragGestureRecognizer>(
              () => VerticalDragGestureRecognizer(debugOwner: this),
              (instance) {
                instance.onStart = (_) => _beginInteraction();
                instance.onUpdate = (details) => _dragBy(dy: details.delta.dy);
                instance.onEnd = (details) => _flingFrom(
                  details.velocity.pixelsPerSecond.dy,
                  Axis.vertical,
                );
                instance.onCancel = _endInteraction;
              },
            ),
      // Horizontal drags belong to the PageView turning the leaves, and are
      // taken from it only while the page is genuinely wider than the window —
      // that is, only once the reader has zoomed in past its width. While
      // zoomed, the edge zones remain the way to turn a page.
      if (metrics.horizontalExtent > 0)
        HorizontalDragGestureRecognizer:
            GestureRecognizerFactoryWithHandlers<
              HorizontalDragGestureRecognizer
            >(() => HorizontalDragGestureRecognizer(debugOwner: this), (
              instance,
            ) {
              instance.onStart = (_) => _beginInteraction();
              instance.onUpdate = (details) => _dragBy(dx: details.delta.dx);
              instance.onEnd = (details) => _flingFrom(
                details.velocity.pixelsPerSecond.dx,
                Axis.horizontal,
              );
              instance.onCancel = _endInteraction;
            }),
      // Registered only when there is somewhere for it to report to, so a
      // surface built without onLongPressAt has nothing extra competing in
      // the arena — in particular it never has to be told apart from a drag
      // that happens to pause mid-flight.
      if (widget.onLongPressAt != null)
        LongPressGestureRecognizer:
            GestureRecognizerFactoryWithHandlers<LongPressGestureRecognizer>(
              () => LongPressGestureRecognizer(debugOwner: this),
              (instance) => instance.onLongPressStart = _onLongPressStart,
            ),
      // Registered only when there is somewhere for it to report to, same as
      // onLongPressAt above. windowWidth/exclusion are refreshed here on
      // every build rather than baked in at construction, since the
      // recognizer instance itself is reused across rebuilds by
      // RawGestureDetector — a rotation must not leave them stale.
      if (widget.onTapAt != null)
        _AyahTapGestureRecognizer:
            GestureRecognizerFactoryWithHandlers<_AyahTapGestureRecognizer>(
              () => _AyahTapGestureRecognizer(debugOwner: this),
              (instance) => instance
                ..windowWidth = metrics.window.width
                ..exclusion = widget.tapExclusionWidth
                ..onTapUp = _onTapUp,
            ),
    };
  }

  @override
  Widget build(BuildContext context) {
    // Built once per layout rather than inside the position's builder below, so
    // a frame of travel moves a painted layer and never rebuilds — let alone
    // re-decodes — the scan itself.
    final scan = RepaintBoundary(child: widget.child);

    return LayoutBuilder(
      builder: (context, constraints) => ValueListenableBuilder<double?>(
        valueListenable: widget.zoom,
        builder: (context, chosenZoom, _) {
          final metrics = _PageMetrics.resolve(
            window: constraints.biggest,
            aspectRatio: widget.aspectRatio,
            chosenZoom: chosenZoom,
          );
          _metrics = metrics;

          return Semantics(
            onScrollUp: metrics.verticalExtent > 0 ? () => _stepBy(1) : null,
            onScrollDown: metrics.verticalExtent > 0 ? () => _stepBy(-1) : null,
            child: Listener(
              onPointerSignal: _onPointerSignal,
              child: RawGestureDetector(
                behavior: HitTestBehavior.opaque,
                gestures: _gestures(metrics),
                child: ClipRect(
                  child: OverflowBox(
                    // The page hangs from the top-left of the window and is
                    // moved from there; centring, when the page is smaller than
                    // the window, is part of the offset itself.
                    alignment: Alignment.topLeft,
                    minWidth: metrics.contentWidth,
                    maxWidth: metrics.contentWidth,
                    minHeight: metrics.contentHeight,
                    maxHeight: metrics.contentHeight,
                    child: ListenableBuilder(
                      listenable: widget.position,
                      builder: (context, child) => Transform.translate(
                        offset: metrics.offsetFor(widget.position),
                        child: child,
                      ),
                      child: scan,
                    ),
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

/// The page as one layout has it: how big it is drawn, and how far it can
/// travel inside the window.
@immutable
class _PageMetrics {
  /// The box the page is seen through.
  final Size window;

  /// Multiples of [window] width the page is drawn at.
  final double zoom;

  /// The zoom at which the whole page is inside the window — the floor, since
  /// there is no reason to shrink a page smaller than the space it has.
  final double minZoom;

  final double maxZoom;

  final double contentWidth;
  final double contentHeight;

  const _PageMetrics({
    required this.window,
    required this.zoom,
    required this.minZoom,
    required this.maxZoom,
    required this.contentWidth,
    required this.contentHeight,
  });

  factory _PageMetrics.resolve({
    required Size window,
    required double aspectRatio,
    required double? chosenZoom,
  }) {
    // A window with no area at all happens during transient layouts; the page
    // has nowhere to be drawn and, more to the point, nothing to divide by.
    if (!window.isFinite || window.width <= 0 || window.height <= 0) {
      return _PageMetrics(
        window: Size.zero,
        zoom: 1,
        minZoom: 1,
        maxZoom: 1,
        contentWidth: 0,
        contentHeight: 0,
      );
    }

    // Whole-page zoom: no wider than the window, and no taller than it either.
    final minZoom = math.min(1.0, window.height * aspectRatio / window.width);
    final maxZoom = math.max(minZoom, _MushafPageSurfaceState._maxZoom);

    // Landscape fits the width; portrait shows the page whole. See the class
    // doc for why the two differ.
    final defaultZoom = window.width > window.height ? 1.0 : minZoom;
    final zoom = (chosenZoom ?? defaultZoom).clamp(minZoom, maxZoom);
    final contentWidth = window.width * zoom;

    return _PageMetrics(
      window: window,
      zoom: zoom,
      minZoom: minZoom,
      maxZoom: maxZoom,
      contentWidth: contentWidth,
      contentHeight: contentWidth / aspectRatio,
    );
  }

  /// Pixels of page beyond the bottom of the window; 0 while it all fits.
  double get verticalExtent => math.max(0, contentHeight - window.height);

  /// Pixels of page beyond the side of the window; 0 unless zoomed in past its
  /// width.
  double get horizontalExtent => math.max(0, contentWidth - window.width);

  /// The same window at a different zoom — what a pinch is heading towards.
  _PageMetrics at(double newZoom, double aspectRatio) => _PageMetrics.resolve(
    window: window,
    aspectRatio: aspectRatio,
    chosenZoom: newZoom,
  );

  /// Where the page has to be moved to for [position] to be showing.
  ///
  /// An axis with no travel centres instead, which is what reproduces the
  /// letterboxed, contained page a portrait reader sees.
  Offset offsetFor(MushafPagePosition position) => Offset(
    horizontalExtent > 0
        ? -position.cross * horizontalExtent
        : (window.width - contentWidth) / 2,
    verticalExtent > 0
        ? -position.progress * verticalExtent
        : (window.height - contentHeight) / 2,
  );

  /// The point of the *page*, as a 0..1 fraction of it in each direction, that
  /// is currently under [local] in the window.
  Offset contentPointAt(Offset local, MushafPagePosition position) {
    if (contentWidth <= 0 || contentHeight <= 0) return Offset.zero;
    final origin = offsetFor(position);
    return Offset(
      (local.dx - origin.dx) / contentWidth,
      (local.dy - origin.dy) / contentHeight,
    );
  }
}

/// The page at the moment a pinch began.
@immutable
class _PinchAnchor {
  final double zoom;

  /// The point of the page under the reader's fingers, which is the point that
  /// has to stay under them.
  final Offset content;

  const _PinchAnchor({required this.zoom, required this.content});
}

/// A pinch, and only a pinch.
///
/// [ScaleGestureRecognizer] claims a sequence as soon as *one* pointer has moved
/// past the pan slop, which would take every drag on the page away from the
/// scroll and from the [PageView] turning the leaves — the well-known reason an
/// `InteractiveViewer` cannot simply be dropped inside a `PageView`. Withholding
/// acceptance until a second finger is down leaves single-finger drags to the
/// recognizers they belong to, while a true pinch still wins the arena outright.
class _PinchGestureRecognizer extends ScaleGestureRecognizer {
  _PinchGestureRecognizer({super.debugOwner});

  @override
  void resolve(GestureDisposition disposition) {
    if (disposition == GestureDisposition.accepted && pointerCount < 2) return;
    super.resolve(disposition);
  }
}

/// A tap recognizer that ignores any pointer whose down event lands within
/// [exclusion] of either edge of [windowWidth] — the strip a caller's own
/// edge-tap zone (turning pages) already owns.
///
/// Registering an ordinary [TapGestureRecognizer] over that same strip would
/// put two same-*type* recognizers in one gesture arena for the same
/// pointer — unlike tap-vs-long-press, which Flutter's arena tells apart by
/// duration, a tap-vs-tap race resolves by pointer-router dispatch order, not
/// anything a caller controls, and the loser simply never fires. Declining to
/// track the pointer at all — before the arena is ever entered — removes the
/// ambiguity outright instead of trying to win it.
class _AyahTapGestureRecognizer extends TapGestureRecognizer {
  _AyahTapGestureRecognizer({super.debugOwner});

  double windowWidth = 0;
  double exclusion = 0;

  @override
  void addAllowedPointer(PointerDownEvent event) {
    final dx = event.localPosition.dx;
    if (exclusion > 0 && (dx < exclusion || dx > windowWidth - exclusion)) {
      return;
    }
    super.addAllowedPointer(event);
  }
}
