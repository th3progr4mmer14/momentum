import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Ilustración de las pestañas que aún no existen, hecha con los colores de
/// los hábitos: columnas (estadísticas) o anillos por cerrar (retos).
class SoonArt extends StatelessWidget {
  final List<Color> colors;
  final bool rings;

  const SoonArt.bars({super.key, required this.colors}) : rings = false;
  const SoonArt.rings({super.key, required this.colors}) : rings = true;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: CustomPaint(
      size: const Size(208, 168),
      painter: _SoonPainter(
        colors,
        rings,
        Theme.of(context).colorScheme.surfaceContainerHigh,
      ),
    ),
  );
}

class _SoonPainter extends CustomPainter {
  final List<Color> colors;
  final bool rings;
  final Color track;

  _SoonPainter(this.colors, this.rings, this.track);

  static const _heights = [0.34, 0.58, 0.46, 0.78, 0.66, 1.0];
  static const _sweeps = [0.82, 0.6, 0.4];

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint();
    if (!rings) {
      const gap = 10.0;
      final w = (size.width - gap * (_heights.length - 1)) / _heights.length;
      for (final (i, h) in _heights.indexed) {
        final left = i * (w + gap);
        RRect bar(double top) => RRect.fromRectAndRadius(
          Rect.fromLTRB(left, top, left + w, size.height),
          Radius.circular(w / 2),
        );
        canvas
          ..drawRRect(bar(0), paint..color = track)
          ..drawRRect(
            bar(size.height * (1 - h)),
            paint..color = colors[(i * 2) % colors.length],
          );
      }
      return;
    }
    paint
      ..style = PaintingStyle.stroke
      ..strokeWidth = 17
      ..strokeCap = StrokeCap.round;
    for (final (i, sweep) in _sweeps.indexed) {
      final rect = Rect.fromCircle(
        center: size.center(Offset.zero),
        radius: size.height / 2 - 9 - i * 24,
      );
      canvas
        ..drawOval(rect, paint..color = track)
        ..drawArc(
          rect,
          -math.pi / 2,
          math.pi * 2 * sweep,
          false,
          paint..color = colors[(i * 3 + 3) % colors.length],
        );
    }
  }

  @override
  bool shouldRepaint(_SoonPainter old) =>
      old.track != track || old.rings != rings || old.colors != colors;
}
