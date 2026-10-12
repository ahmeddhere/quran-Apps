import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../../../../core/theme/app_tokens.dart';
import '../../domain/qibla_calculator.dart';

/// The compass face: a rotating rose (N/E/S/W and degree ticks) with the
/// Kaaba marked at its true bearing, turning under a fixed pointer at the
/// top that stands for "where the phone is pointing". Turning the phone
/// toward the Kaaba brings the marker up to that fixed pointer — the reader
/// never has to do the arithmetic themselves.
///
/// [heading] is null on a device with no magnetometer or before the first
/// reading arrives — the rose then sits fixed at north with the Kaaba marker
/// at its true bearing, which is still correct, just not live.
class QiblaCompassDial extends StatefulWidget {
  final double? heading;
  final double qiblaBearing;
  final bool isAligned;

  const QiblaCompassDial({
    super.key,
    required this.heading,
    required this.qiblaBearing,
    required this.isAligned,
  });

  @override
  State<QiblaCompassDial> createState() => _QiblaCompassDialState();
}

class _QiblaCompassDialState extends State<QiblaCompassDial> {
  /// Radians, unbounded — accumulated rather than wrapped to `[0, 2π)`, so a
  /// heading crossing the 0/360° seam animates as one continuous sweep
  /// instead of snapping the long way around.
  double _displayedAngle = 0;
  bool _wasAligned = false;

  @override
  void initState() {
    super.initState();
    _displayedAngle = -_headingRadians(widget.heading);
    _wasAligned = widget.isAligned;
  }

  @override
  void didUpdateWidget(covariant QiblaCompassDial oldWidget) {
    super.didUpdateWidget(oldWidget);
    final target = -_headingRadians(widget.heading);
    final currentMod = _displayedAngle % (2 * pi);
    final deltaDegrees = QiblaCalculator.shortestAngleDelta(
      currentMod * 180 / pi,
      target * 180 / pi,
    );
    _displayedAngle += deltaDegrees * pi / 180;

    // The moment the phone lines up with the Kaaba, now that there is no
    // "you're facing the Qibla" text anywhere on screen — a firm buzz plus
    // a short tone is the whole signal, noticeable without having to be
    // looking at the dial at all.
    if (widget.isAligned && !_wasAligned) {
      HapticFeedback.heavyImpact();
      SystemSound.play(SystemSoundType.click);
    }
    _wasAligned = widget.isAligned;
  }

  double _headingRadians(double? heading) => (heading ?? 0) * pi / 180;

  /// Where the Kaaba marker sits on the rose, as fractional `Alignment`
  /// coordinates (which are already `-1..1` across the box, so this needs
  /// no pixel size of its own — see [Align] above).
  Alignment _kaabaAlignment(double qiblaBearing) {
    final angle = qiblaBearing * pi / 180 - pi / 2;
    return Alignment(cos(angle) * 0.92, sin(angle) * 0.92);
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return AspectRatio(
      aspectRatio: 1,
      child: Stack(
        alignment: Alignment.center,
        children: [
          DecoratedBox(
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: scheme.surface,
              boxShadow: [
                BoxShadow(
                  color: scheme.shadow.withValues(alpha: 0.12),
                  blurRadius: 24,
                  spreadRadius: 2,
                ),
              ],
              border: Border.all(
                color: widget.isAligned
                    ? scheme.tertiary
                    : scheme.outlineVariant.withValues(alpha: 0.6),
                width: widget.isAligned ? 2 : 1,
              ),
            ),
          ),
          TweenAnimationBuilder<double>(
            tween: Tween(begin: _displayedAngle, end: _displayedAngle),
            duration: AppMotion.duration(context, AppMotion.standard),
            curve: AppMotion.enter,
            builder: (context, angle, child) =>
                Transform.rotate(angle: angle, child: child),
            child: Stack(
              fit: StackFit.expand,
              alignment: Alignment.center,
              children: [
                CustomPaint(
                  painter: _CompassFacePainter(
                    tickColor: scheme.outlineVariant,
                    labelColor: scheme.onSurfaceVariant,
                    labelStyle: Theme.of(context).textTheme.labelLarge,
                    northColor: scheme.primary,
                  ),
                ),
                // The Kaaba marker sits on the rose itself (not the fixed
                // pointer), so rotating the rose toward true bearing carries
                // the marker along with it — once it meets the fixed
                // pointer at the top, the device is facing the Kaaba.
                // Alignment's -1..1 coordinates are already a fraction of
                // the box, so this needs no pixel size of its own.
                Align(
                  alignment: _kaabaAlignment(widget.qiblaBearing),
                  child: _KaabaMarker(
                    glowColor: widget.isAligned
                        ? scheme.tertiary
                        : scheme.secondary,
                  ),
                ),
              ],
            ),
          ),
          // Fixed pointer: "the top of the phone points here" — never
          // rotates, so it always reads as the device's own forward
          // direction rather than part of the moving dial.
          Positioned(
            top: 4,
            child: _FixedPointer(
              color: widget.isAligned ? scheme.tertiary : scheme.primary,
            ),
          ),
          FractionallySizedBox(
            widthFactor: 0.32,
            heightFactor: 0.32,
            child: DecoratedBox(
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: scheme.surfaceContainerHighest,
              ),
              child: Center(
                child: Icon(
                  Icons.mosque_outlined,
                  color: widget.isAligned ? scheme.tertiary : scheme.primary,
                  size: AppIconSize.appBar,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _FixedPointer extends StatelessWidget {
  final Color color;

  const _FixedPointer({required this.color});

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: const Size(18, 14),
      painter: _TrianglePainter(color: color),
    );
  }
}

class _TrianglePainter extends CustomPainter {
  final Color color;

  const _TrianglePainter({required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()
      ..moveTo(size.width / 2, size.height)
      ..lineTo(0, 0)
      ..lineTo(size.width, 0)
      ..close();
    canvas.drawPath(path, Paint()..color = color);
  }

  @override
  bool shouldRepaint(covariant _TrianglePainter oldDelegate) =>
      oldDelegate.color != color;
}

/// The rose itself: N/E/S/W labels and minor degree ticks every 30°. The
/// Kaaba marker is a separate widget (see [_KaabaMarker]) positioned on top
/// of this at the same bearing, rather than drawn here, since it needs real
/// detail (the kiswah's black-and-gold) that reads better as decorated
/// boxes than as canvas paths.
class _CompassFacePainter extends CustomPainter {
  final Color tickColor;
  final Color labelColor;

  /// The cardinal letters' type — the theme's label style, coloured here.
  final TextStyle? labelStyle;
  final Color northColor;

  const _CompassFacePainter({
    required this.tickColor,
    required this.labelColor,
    this.labelStyle,
    required this.northColor,
  });

  static const _cardinals = ['N', 'E', 'S', 'W'];

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final radius = size.width / 2;

    for (var degrees = 0; degrees < 360; degrees += 30) {
      final isCardinal = degrees % 90 == 0;
      final angle = degrees * pi / 180 - pi / 2;
      final outer = center + Offset(cos(angle), sin(angle)) * radius * 0.92;
      final inner =
          center +
          Offset(cos(angle), sin(angle)) * radius * (isCardinal ? 0.78 : 0.84);
      canvas.drawLine(
        inner,
        outer,
        Paint()
          ..color = degrees == 0 ? northColor : tickColor
          ..strokeWidth = isCardinal ? 2.5 : 1.5,
      );

      if (isCardinal) {
        final label = _cardinals[degrees ~/ 90];
        final textPainter = TextPainter(
          text: TextSpan(
            text: label,
            style: (labelStyle ?? const TextStyle()).copyWith(
              color: degrees == 0 ? northColor : labelColor,
              fontWeight: FontWeight.w700,
            ),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
        final labelCenter =
            center + Offset(cos(angle), sin(angle)) * radius * 0.68;
        textPainter.paint(
          canvas,
          labelCenter - Offset(textPainter.width / 2, textPainter.height / 2),
        );
      }
    }
  }

  @override
  bool shouldRepaint(covariant _CompassFacePainter oldDelegate) =>
      oldDelegate.tickColor != tickColor ||
      oldDelegate.labelColor != labelColor ||
      oldDelegate.northColor != northColor;
}

/// The Kaaba marker itself: a small black cube with the kiswah's gold band,
/// rather than a plain coloured dot — recognisable at a glance as "the
/// Kaaba" instead of just "a marker". [glowColor] carries the alignment
/// feedback (tertiary once facing it, secondary otherwise) as a soft halo
/// behind the cube, so the cube's own colours stay true to the real thing.
class _KaabaMarker extends StatelessWidget {
  final Color glowColor;

  const _KaabaMarker({required this.glowColor});

  static const double _cubeSize = 20;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: _cubeSize + 12,
      height: _cubeSize + 12,
      child: Stack(
        alignment: Alignment.center,
        children: [
          // A soft halo carries the alignment feedback (tertiary once
          // facing it, secondary otherwise) so the icon's own black/gold
          // stays true to the real Kaaba rather than being tinted.
          DecoratedBox(
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: glowColor.withValues(alpha: 0.3),
              boxShadow: [
                BoxShadow(
                  color: glowColor.withValues(alpha: 0.55),
                  blurRadius: 10,
                  spreadRadius: 1,
                ),
              ],
            ),
          ),
          DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(5),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.35),
                  blurRadius: 4,
                  offset: const Offset(0, 1),
                ),
              ],
            ),
            child: SvgPicture.asset(
              'assets/icon/kaaba.svg',
              width: _cubeSize,
              height: _cubeSize,
            ),
          ),
        ],
      ),
    );
  }
}
