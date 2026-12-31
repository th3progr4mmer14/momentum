import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/theme/app_tokens.dart';

/// Anillo de avance (0–1) con contenido al centro. Se anima al cambiar.
class ProgressRing extends StatelessWidget {
  final double fraction;
  final double size;
  final double strokeWidth;
  final Color color;
  final Color trackColor;
  final Widget? child;

  /// false si el avance llega en pasitos continuos (temporizador): animar
  /// cada uno repintaría sin parar.
  final bool animate;

  const ProgressRing({
    super.key,
    required this.fraction,
    required this.size,
    required this.color,
    required this.trackColor,
    this.strokeWidth = 4,
    this.child,
    this.animate = true,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox.square(
      dimension: size,
      child: TweenAnimationBuilder<double>(
        tween: Tween(end: fraction.clamp(0.0, 1.0)),
        duration: animate
            ? AppMotion.of(context, AppMotion.fill)
            : Duration.zero,
        curve: AppMotion.curve,
        builder: (_, value, child) => CustomPaint(
          painter: _RingPainter(value, strokeWidth, color, trackColor),
          child: child,
        ),
        child: Center(child: child),
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  final double fraction;
  final double stroke;
  final Color color;
  final Color track;

  _RingPainter(this.fraction, this.stroke, this.color, this.track);

  @override
  void paint(Canvas canvas, Size size) {
    final rect = (Offset.zero & size).deflate(stroke / 2);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round;
    canvas.drawOval(rect, paint..color = track);
    if (fraction <= 0) return;
    canvas.drawArc(
      rect,
      -math.pi / 2,
      math.pi * 2 * fraction,
      false,
      paint..color = color,
    );
  }

  @override
  bool shouldRepaint(_RingPainter old) =>
      old.fraction != fraction ||
      old.color != color ||
      old.track != track ||
      old.stroke != stroke;
}
