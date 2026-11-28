import 'dart:math';

import 'package:flutter/material.dart';

/// The counter's dial in miniature: a ring of beads that fills clockwise
/// from the top as [fraction] grows, with [label] in its centre. Each dhikr
/// in the list wears one, so the list reads like a shelf of small misbahas.
class TasbihMiniDial extends StatelessWidget {
  final double fraction;
  final String label;
  final double size;
  final Color fillColor;
  final Color emptyColor;
  final TextStyle? labelStyle;

  const TasbihMiniDial({
    super.key,
    required this.fraction,
    required this.label,
    required this.fillColor,
    required this.emptyColor,
    this.labelStyle,
    this.size = 56,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox.square(
      dimension: size,
      child: CustomPaint(
        painter: _RingPainter(
          fraction: fraction.clamp(0.0, 1.0),
          fill: fillColor,
          empty: emptyColor,
        ),
        child: Center(
          child: Padding(
            padding: EdgeInsets.all(size * 0.2),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(label, style: labelStyle, maxLines: 1),
            ),
          ),
        ),
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  static const int _beads = 20;

  final double fraction;
  final Color fill;
  final Color empty;

  _RingPainter({
    required this.fraction,
    required this.fill,
    required this.empty,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final beadRadius = size.width * 0.05;
    final ring = size.width / 2 - beadRadius;
    // Any progress lights at least the first bead, so one tap shows.
    final lit = fraction <= 0 ? 0 : max(1, (fraction * _beads).floor());
    final paint = Paint()..isAntiAlias = true;
    for (var i = 0; i < _beads; i++) {
      final angle = 2 * pi * i / _beads - pi / 2;
      final c = center + Offset(cos(angle), sin(angle)) * ring;
      final on = i < lit;
      paint.color = on ? fill : empty;
      canvas.drawCircle(c, on ? beadRadius : beadRadius * 0.8, paint);
    }
  }

  @override
  bool shouldRepaint(_RingPainter old) =>
      old.fraction != fraction || old.fill != fill || old.empty != empty;
}
