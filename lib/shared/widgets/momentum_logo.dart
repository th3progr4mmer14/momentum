import 'dart:math' as math;

import 'package:flutter/material.dart';

/// El logo de assets/branding/momentum_splash_logo.png, dibujado: un anillo
/// de progreso con una M. [progress] es cuánto del anillo está lleno (en el
/// PNG, 0.75).
class MomentumLogoPainter extends CustomPainter {
  static const Color ring = Color(0xFFFFD43B);
  static const Color track = Color(0xFF2A2838);
  static const Color letter = Color(0xFFF4F1FF);
  static const double restingProgress = 0.75;

  final double progress;

  const MomentumLogoPainter({this.progress = restingProgress});

  // Medidas del PNG, en su lienzo de 1024.
  static const double _canvas = 1024;
  static const double _radius = 352;
  static const double _ringWidth = 102;
  static const double _letterWidth = 76;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / _canvas, size.height / _canvas);
    const center = Offset(_canvas / 2, _canvas / 2);
    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..strokeWidth = _ringWidth;

    canvas.drawCircle(center, _radius, stroke..color = track);
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: _radius),
      -math.pi / 2,
      2 * math.pi * progress.clamp(0.0, 1.0),
      false,
      stroke..color = ring,
    );
    canvas.drawPath(
      Path()
        ..moveTo(353, 671)
        ..lineTo(353, 364)
        ..lineTo(512, 535)
        ..lineTo(671, 364)
        ..lineTo(671, 671),
      stroke
        ..color = letter
        ..strokeWidth = _letterWidth,
    );
  }

  @override
  bool shouldRepaint(MomentumLogoPainter old) => old.progress != progress;
}
