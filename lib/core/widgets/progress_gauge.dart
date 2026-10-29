import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme/app_tokens.dart';

/// The app's one progress ring: a coloured arc for what's done and a faint
/// track for what's left, split by a small gap at each end, with round caps.
///
/// With a [value], the arc eases to each new figure (counting up from zero
/// when it first appears) and, when [showValue], the whole percent sits in
/// the middle, followed by [suffix]. With no [value] — work whose size isn't
/// known yet — a short arc of the same ring turns round it instead, so
/// "loading" and "downloading" read as the same thing everywhere.
class ProgressGauge extends StatefulWidget {
  /// 0..1, or null while there is nothing to measure yet.
  final double? value;
  final double size;
  final Color color;

  /// The unfilled part. Defaults to [color] at low opacity.
  final Color? trackColor;

  /// Defaults to a tenth of [size].
  final double? strokeWidth;

  final bool showValue;
  final String suffix;
  final Color? textColor;

  /// The percent's own size. Defaults to a share of [size] that fits "100".
  final double? fontSize;

  const ProgressGauge({
    super.key,
    required this.value,
    required this.size,
    required this.color,
    this.trackColor,
    this.strokeWidth,
    this.showValue = true,
    this.suffix = '',
    this.textColor,
    this.fontSize,
  });

  @override
  State<ProgressGauge> createState() => _ProgressGaugeState();
}

class _ProgressGaugeState extends State<ProgressGauge>
    with TickerProviderStateMixin {
  /// The share of the ring the turning arc covers while there is no value.
  static const double _spinnerArc = 0.28;

  AnimationController? _spin;

  @override
  void initState() {
    super.initState();
    _syncSpin();
  }

  @override
  void didUpdateWidget(ProgressGauge oldWidget) {
    super.didUpdateWidget(oldWidget);
    _syncSpin();
  }

  void _syncSpin() {
    if (widget.value == null) {
      _spin ??= AnimationController(
        vsync: this,
        duration: const Duration(milliseconds: 1100),
      )..repeat();
    } else {
      _spin?.dispose();
      _spin = null;
    }
  }

  @override
  void dispose() {
    _spin?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final stroke = widget.strokeWidth ?? widget.size * 0.1;
    final track = widget.trackColor ?? widget.color.withValues(alpha: 0.15);

    _GaugePainter painter(double value, {double turn = 0}) => _GaugePainter(
      value: value,
      turn: turn,
      color: widget.color,
      trackColor: track,
      strokeWidth: stroke,
    );

    final spin = _spin;
    if (spin != null) {
      return SizedBox.square(
        dimension: widget.size,
        child: AnimatedBuilder(
          animation: spin,
          builder: (context, _) =>
              CustomPaint(painter: painter(_spinnerArc, turn: spin.value)),
        ),
      );
    }

    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: widget.value!.clamp(0.0, 1.0)),
      duration: AppMotion.duration(context, const Duration(milliseconds: 600)),
      curve: Curves.easeOutCubic,
      builder: (context, animated, _) => SizedBox.square(
        dimension: widget.size,
        child: CustomPaint(
          painter: painter(animated),
          child: widget.showValue
              ? Center(
                  child: Text(
                    '${(animated * 100).round()}${widget.suffix}',
                    maxLines: 1,
                    style: TextStyle(
                      color: widget.textColor ?? widget.color,
                      fontSize: widget.fontSize ?? widget.size * 0.3,
                      fontWeight: FontWeight.w600,
                      height: 1,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                )
              : null,
        ),
      ),
    );
  }
}

class _GaugePainter extends CustomPainter {
  final double value;

  /// How far round the whole gauge is turned, in turns: 0 starts the arc at
  /// the top.
  final double turn;
  final Color color;
  final Color trackColor;
  final double strokeWidth;

  const _GaugePainter({
    required this.value,
    required this.turn,
    required this.color,
    required this.trackColor,
    required this.strokeWidth,
  });

  @override
  void paint(Canvas canvas, Size size) {
    const full = 2 * math.pi;
    final top = -math.pi / 2 + turn * full;
    final radius = (size.shortestSide - strokeWidth) / 2;
    final rect = Rect.fromCircle(
      center: size.center(Offset.zero),
      radius: radius,
    );

    // Each round cap reaches half a stroke past its arc's end, so the gap
    // between arcs is the two caps plus a visible sliver.
    final gap = strokeWidth / radius + full * 0.03;

    Paint pen(Color c) => Paint()
      ..color = c
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round;

    final done = value * full;
    if (value <= 0) {
      canvas.drawArc(rect, top, full, false, pen(trackColor));
      return;
    }
    if (value >= 1) {
      canvas.drawArc(rect, top, full, false, pen(color));
      return;
    }

    final trackSweep = full - done - gap;
    if (trackSweep > 0) {
      canvas.drawArc(
        rect,
        top + done + gap / 2,
        trackSweep,
        false,
        pen(trackColor),
      );
    }
    // A sliver of progress still shows as a dot rather than nothing.
    final doneSweep = math.max(done - gap, 0.001);
    canvas.drawArc(rect, top + gap / 2, doneSweep, false, pen(color));
  }

  @override
  bool shouldRepaint(_GaugePainter old) =>
      old.value != value ||
      old.turn != turn ||
      old.color != color ||
      old.trackColor != trackColor ||
      old.strokeWidth != strokeWidth;
}
