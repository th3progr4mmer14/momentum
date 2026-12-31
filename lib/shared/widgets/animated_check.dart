import 'package:flutter/material.dart';

import '../../core/theme/app_tokens.dart';

/// Palomita que se dibuja trazo a trazo al pasar a [checked].
class AnimatedCheck extends StatelessWidget {
  final bool checked;
  final double size;
  final Color color;
  final double strokeWidth;

  const AnimatedCheck({
    super.key,
    required this.checked,
    required this.size,
    required this.color,
    this.strokeWidth = 3.5,
  });

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    tween: Tween(end: checked ? 1 : 0),
    duration: AppMotion.of(context, AppMotion.medium),
    curve: AppMotion.curve,
    builder: (_, t, _) => CustomPaint(
      size: Size.square(size),
      painter: _CheckPainter(t, color, strokeWidth),
    ),
  );
}

class _CheckPainter extends CustomPainter {
  final double t;
  final Color color;
  final double stroke;

  _CheckPainter(this.t, this.color, this.stroke);

  @override
  void paint(Canvas canvas, Size size) {
    if (t <= 0) return;
    paintCheck(canvas, Offset.zero & size, color, stroke, t);
  }

  @override
  bool shouldRepaint(_CheckPainter old) =>
      old.t != t || old.color != color || old.stroke != stroke;
}

/// Dibuja la palomita dentro de [box] hasta el avance [t] (0–1).
void paintCheck(
  Canvas canvas,
  Rect box,
  Color color,
  double stroke, [
  double t = 1,
]) {
  Offset p(double x, double y) =>
      Offset(box.left + box.width * x, box.top + box.height * y);
  final path = Path()
    ..moveTo(p(0.22, 0.53).dx, p(0.22, 0.53).dy)
    ..lineTo(p(0.42, 0.72).dx, p(0.42, 0.72).dy)
    ..lineTo(p(0.78, 0.31).dx, p(0.78, 0.31).dy);
  final metric = path.computeMetrics().first;
  canvas.drawPath(
    metric.extractPath(0, metric.length * t),
    Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..color = color,
  );
}
