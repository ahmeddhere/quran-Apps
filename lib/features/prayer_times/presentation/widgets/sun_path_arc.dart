import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_tokens.dart';
import '../../domain/prayer_times_calculator.dart';

/// The day drawn as the sun's path: a curve from Fajr to Isha, above the
/// horizon between sunrise and Maghrib and dotted below it, with a tick at
/// each prayer and a dot for "now".
///
/// Time runs in the reading direction, so the arc mirrors in Arabic. The
/// "now" dot travels in from Fajr once when the screen opens — a one-off
/// reveal, skipped under reduce-motion.
class SunPathArc extends StatefulWidget {
  final PrayerDay day;
  final DateTime now;
  final Prayer next;
  final double height;

  /// Overrides for drawing on a dark panel; each defaults to the sheet's
  /// own colour.
  final Color? curveColor;
  final Color? horizonColor;
  final Color? dotColor;
  final Color? haloColor;
  final Color? ringFillColor;

  const SunPathArc({
    super.key,
    required this.day,
    required this.now,
    required this.next,
    this.height = 92,
    this.curveColor,
    this.horizonColor,
    this.dotColor,
    this.haloColor,
    this.ringFillColor,
  });

  @override
  State<SunPathArc> createState() => _SunPathArcState();
}

class _SunPathArcState extends State<SunPathArc>
    with SingleTickerProviderStateMixin {
  late final AnimationController _reveal = AnimationController(vsync: this);
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    final duration = AppMotion.duration(
      context,
      const Duration(milliseconds: 700),
    );
    if (duration == Duration.zero) {
      _reveal.value = 1;
    } else {
      _reveal.duration = duration;
      _reveal.forward();
    }
  }

  @override
  void dispose() {
    _reveal.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final colors = AppColors.of(context);

    return SizedBox(
      height: widget.height,
      width: double.infinity,
      child: AnimatedBuilder(
        animation: _reveal,
        builder: (context, _) => CustomPaint(
          painter: _ArcPainter(
            day: widget.day,
            now: widget.now,
            next: widget.next,
            reveal: Curves.easeOutCubic.transform(_reveal.value),
            rtl: Directionality.of(context) == TextDirection.rtl,
            curve: widget.curveColor ?? scheme.onSurfaceVariant,
            horizon: widget.horizonColor ?? scheme.outlineVariant,
            accent: widget.dotColor ?? colors.accent,
            halo: widget.haloColor ?? colors.tint,
            surface: widget.ringFillColor ?? scheme.surface,
          ),
        ),
      ),
    );
  }
}

class _ArcPainter extends CustomPainter {
  final PrayerDay day;
  final DateTime now;
  final Prayer next;
  final double reveal;
  final bool rtl;
  final Color curve;
  final Color horizon;
  final Color accent;
  final Color halo;
  final Color surface;

  _ArcPainter({
    required this.day,
    required this.now,
    required this.next,
    required this.reveal,
    required this.rtl,
    required this.curve,
    required this.horizon,
    required this.accent,
    required this.halo,
    required this.surface,
  });

  static const double _pad = 10;
  static const double _dip = 0.22;

  double _minutes(DateTime t) => t.difference(day[Prayer.fajr]).inSeconds / 60;

  /// 0..1 across the day, Fajr to Isha.
  double _fraction(DateTime t) {
    final span = _minutes(day[Prayer.isha]);
    if (span <= 0) return 0;
    return (_minutes(t) / span).clamp(0.0, 1.0);
  }

  late final double _rise = _fraction(day[Prayer.sunrise]);
  late final double _set = _fraction(day[Prayer.maghrib]);

  /// Height above the horizon in -_dip..1: a sine hump between sunrise and
  /// Maghrib, a shallow dip either side.
  double _altitude(double f) {
    if (f >= _rise && f <= _set) {
      return math.sin(math.pi * (f - _rise) / (_set - _rise));
    }
    if (f < _rise) return _rise == 0 ? 0 : -_dip * (_rise - f) / _rise;
    return _set == 1 ? 0 : -_dip * (f - _set) / (1 - _set);
  }

  Offset _point(Size size, double f) {
    final width = size.width - _pad * 2;
    final x = _pad + (rtl ? 1 - f : f) * width;
    final horizonY = size.height * 0.76;
    final y = horizonY - _altitude(f) * (horizonY - _pad);
    return Offset(x, y);
  }

  @override
  void paint(Canvas canvas, Size size) {
    final horizonY = size.height * 0.76;
    canvas.drawLine(
      Offset(0, horizonY),
      Offset(size.width, horizonY),
      Paint()
        ..color = horizon
        ..strokeWidth = 1,
    );

    // Night: dotted, from Fajr to sunrise and Maghrib to Isha.
    final nightPaint = Paint()..color = curve.withValues(alpha: 0.4);
    const dots = 9;
    for (var i = 0; i <= dots; i++) {
      canvas.drawCircle(_point(size, _rise * i / dots), 0.9, nightPaint);
      canvas.drawCircle(
        _point(size, _set + (1 - _set) * i / dots),
        0.9,
        nightPaint,
      );
    }

    // Day: one solid stroke over the horizon.
    final path = Path();
    const steps = 80;
    for (var i = 0; i <= steps; i++) {
      final p = _point(size, _rise + (_set - _rise) * i / steps);
      i == 0 ? path.moveTo(p.dx, p.dy) : path.lineTo(p.dx, p.dy);
    }
    canvas.drawPath(
      path,
      Paint()
        ..color = curve.withValues(alpha: 0.55)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6
        ..strokeCap = StrokeCap.round,
    );

    // A tick per prayer; the next one ringed in the accent.
    for (final prayer in Prayer.values) {
      final p = _point(size, _fraction(day[prayer]));
      if (prayer == next) {
        canvas.drawCircle(p, 5.5, Paint()..color = surface);
        canvas.drawCircle(
          p,
          5,
          Paint()
            ..color = accent
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2,
        );
      } else {
        canvas.drawCircle(
          p,
          prayer.isPrayer ? 3 : 2,
          Paint()
            ..color = curve.withValues(alpha: prayer.isPrayer ? 0.75 : 0.4),
        );
      }
    }

    // Now: travels in from Fajr on open.
    final nowP = _point(size, _fraction(now) * reveal);
    canvas.drawCircle(nowP, 10, Paint()..color = halo);
    canvas.drawCircle(nowP, 5, Paint()..color = accent);
  }

  @override
  bool shouldRepaint(_ArcPainter old) =>
      old.reveal != reveal ||
      old.now.minute != now.minute ||
      old.day != day ||
      old.next != next ||
      old.rtl != rtl ||
      old.accent != accent ||
      old.curve != curve;
}
