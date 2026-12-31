import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../shared/widgets/animated_check.dart';
import '../../../habits/presentation/habit_style.dart';
import '../../domain/medals.dart';

/// Color de una medalla. Las rachas recorren la paleta conforme crecen.
Color medalColor(Medal m) => switch (m.category) {
  MedalCategory.streak => switch (m.value) {
    < 7 => habitColors[6], // ámbar
    < 14 => habitColors[5], // naranja
    < 30 => habitColors[4], // coral
    < 60 => habitColors[3], // rosa
    < 100 => habitColors[2], // morado
    < 180 => habitColors[1], // índigo
    < 365 => habitColors[0], // azul
    _ => habitColors[9], // turquesa
  },
  MedalCategory.habitStreak => habitColors[9],
  MedalCategory.challenge =>
    m.habitId == null ? AppColors.spark : habitColors[3],
  MedalCategory.total => habitColors[1],
  MedalCategory.first => habitColors[7],
};

/// Una medalla dibujada: la silueta y el emblema dicen la categoría; el
/// número, el logro.
class MedalArt extends StatelessWidget {
  final Medal medal;
  final double size;
  final bool locked;

  /// Paso del brillo, de 0 a 1. En los extremos no se ve.
  final double shine;

  const MedalArt({
    super.key,
    required this.medal,
    this.size = 84,
    this.locked = false,
    this.shine = 0,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return ExcludeSemantics(
      child: CustomPaint(
        size: Size.square(size),
        painter: MedalPainter(
          medal: medal,
          color: locked ? scheme.surfaceContainerHighest : medalColor(medal),
          ink: locked ? scheme.onSurfaceVariant : AppColors.ink,
          flat: locked,
          shine: shine,
        ),
      ),
    );
  }
}

class MedalPainter extends CustomPainter {
  final Medal medal;
  final Color color;
  final Color ink;

  /// Sin canto ni luz (bloqueada).
  final bool flat;
  final double shine;

  MedalPainter({
    required this.medal,
    required this.color,
    required this.ink,
    this.flat = false,
    this.shine = 0,
  });

  /// Silueta de cada categoría dentro de un círculo de radio [r].
  Path _shape(Offset c, double r) => switch (medal.category) {
    // Engrane suave: energía que gira.
    MedalCategory.streak => _wavy(c, r, lobes: 10, depth: 0.06),
    // Flor de cinco pétalos: algo que empieza.
    MedalCategory.first => _wavy(c, r, lobes: 5, depth: 0.11),
    MedalCategory.habitStreak => _polygon(c, r, sides: 6),
    // Rombo.
    MedalCategory.challenge => _polygon(c, r * 1.06, sides: 4),
    MedalCategory.total => _polygon(c, r * 1.12, sides: 4, turn: math.pi / 4),
  };

  static Path _wavy(
    Offset c,
    double r, {
    required int lobes,
    required double depth,
  }) {
    final path = Path();
    const steps = 180;
    for (var i = 0; i < steps; i++) {
      final a = -math.pi / 2 + i * 2 * math.pi / steps;
      final k = r * (1 - depth + depth * math.cos(lobes * (a + math.pi / 2)));
      final p = c + Offset(math.cos(a), math.sin(a)) * k;
      i == 0 ? path.moveTo(p.dx, p.dy) : path.lineTo(p.dx, p.dy);
    }
    return path..close();
  }

  /// Polígono con las esquinas muy redondeadas.
  static Path _polygon(
    Offset c,
    double r, {
    required int sides,
    double turn = 0,
  }) {
    Offset corner(int i) {
      final a = -math.pi / 2 + turn + i * 2 * math.pi / sides;
      return c + Offset(math.cos(a), math.sin(a)) * r;
    }

    const cut = 0.3;
    final path = Path();
    for (var i = 0; i < sides; i++) {
      final p = corner(i);
      final a = Offset.lerp(p, corner(i - 1), cut)!;
      final b = Offset.lerp(p, corner(i + 1), cut)!;
      i == 0 ? path.moveTo(a.dx, a.dy) : path.lineTo(a.dx, a.dy);
      path.quadraticBezierTo(p.dx, p.dy, b.dx, b.dy);
    }
    return path..close();
  }

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.shortestSide;
    final c = size.center(Offset(0, flat ? 0 : -s * 0.025));
    final r = s * 0.46;
    final face = _shape(c, r);

    if (!flat) {
      canvas.drawPath(
        face.shift(Offset(0, s * 0.05)),
        Paint()..color = Color.lerp(color, AppColors.ink, 0.42)!,
      );
    }
    canvas.drawPath(face, Paint()..color = color);

    if (!flat) {
      canvas.save();
      canvas.clipPath(face);
      // Media cara más clara, en diagonal.
      canvas.drawPath(
        Path()
          ..moveTo(c.dx - s, c.dy - s)
          ..lineTo(c.dx + s * 0.62, c.dy - s)
          ..lineTo(c.dx - s * 0.62, c.dy + s)
          ..lineTo(c.dx - s, c.dy + s)
          ..close(),
        Paint()..color = Colors.white.withValues(alpha: 0.2),
      );
      if (shine > 0 && shine < 1) {
        final x = c.dx + s * (shine * 2.4 - 1.2);
        canvas.drawPath(
          Path()
            ..moveTo(x + s * 0.3, c.dy - s * 0.6)
            ..lineTo(x + s * 0.52, c.dy - s * 0.6)
            ..lineTo(x - s * 0.08, c.dy + s * 0.6)
            ..lineTo(x - s * 0.3, c.dy + s * 0.6)
            ..close(),
          Paint()..color = Colors.white.withValues(alpha: 0.6),
        );
      }
      canvas.restore();
    }
    canvas.drawPath(
      _shape(c, r * 0.86),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = s * 0.018
        ..color = ink.withValues(alpha: flat ? 0.28 : 0.38),
    );

    if (medal.value == 0) {
      _emblem(canvas, Rect.fromCircle(center: c, radius: s * 0.2));
      return;
    }
    _emblem(
      canvas,
      Rect.fromCircle(center: c - Offset(0, s * 0.155), radius: s * 0.115),
    );
    final digits = '${medal.value}';
    final number = TextPainter(
      text: TextSpan(
        text: digits,
        style: TextStyle(
          fontFamily: AppTheme.fontFamily,
          fontWeight: FontWeight.w800,
          fontSize: s * (digits.length > 3 ? 0.22 : 0.29),
          height: 1,
          color: ink,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    number.paint(canvas, c + Offset(-number.width / 2, -s * 0.015));
  }

  void _emblem(Canvas canvas, Rect box) {
    Offset p(double x, double y) =>
        Offset(box.left + box.width * x, box.top + box.height * y);
    final fill = Paint()..color = ink;
    final line = Paint()
      ..color = ink
      ..style = PaintingStyle.stroke
      ..strokeWidth = box.width * 0.16
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    void curve(Path path, Offset a, Offset b, Offset end) =>
        path.cubicTo(a.dx, a.dy, b.dx, b.dy, end.dx, end.dy);

    switch (medal.category) {
      case MedalCategory.streak: // llama
        final path = Path()..moveTo(p(0.56, 0).dx, p(0.56, 0).dy);
        curve(path, p(0.62, 0.26), p(0.92, 0.36), p(0.9, 0.66));
        curve(path, p(0.88, 0.9), p(0.7, 1), p(0.5, 1));
        curve(path, p(0.28, 1), p(0.1, 0.88), p(0.1, 0.62));
        curve(path, p(0.1, 0.46), p(0.2, 0.36), p(0.28, 0.26));
        curve(path, p(0.3, 0.38), p(0.36, 0.42), p(0.42, 0.42));
        curve(path, p(0.5, 0.3), p(0.46, 0.14), p(0.56, 0));
        canvas.drawPath(path, fill);
      case MedalCategory.habitStreak: // vuelta completa
        const start = -math.pi * 0.32;
        canvas.drawArc(
          box.deflate(box.width * 0.12),
          start,
          math.pi * 1.62,
          false,
          line,
        );
        final tip = Path()
          ..moveTo(p(0.6, -0.08).dx, p(0.6, -0.08).dy)
          ..lineTo(p(0.98, 0.12).dx, p(0.98, 0.12).dy)
          ..lineTo(p(0.64, 0.42).dx, p(0.64, 0.42).dy)
          ..close();
        canvas.drawPath(tip, fill);
      case MedalCategory.challenge: // bandera
        canvas.drawLine(p(0.2, 0.05), p(0.2, 0.98), line);
        final path = Path()..moveTo(p(0.2, 0.05).dx, p(0.2, 0.05).dy);
        curve(path, p(0.45, -0.08), p(0.62, 0.2), p(0.96, 0.06));
        path.lineTo(p(0.96, 0.56).dx, p(0.96, 0.56).dy);
        curve(path, p(0.62, 0.7), p(0.45, 0.42), p(0.2, 0.56));
        canvas.drawPath(path..close(), fill);
      case MedalCategory.total: // palomita
        paintCheck(canvas, box.inflate(box.width * 0.22), ink, box.width * 0.2);
      case MedalCategory.first: // chispa
        final path = Path()..moveTo(p(0.5, 0).dx, p(0.5, 0).dy);
        for (final (mid, end) in [
          (p(0.56, 0.44), p(1, 0.5)),
          (p(0.56, 0.56), p(0.5, 1)),
          (p(0.44, 0.56), p(0, 0.5)),
          (p(0.44, 0.44), p(0.5, 0)),
        ]) {
          path.quadraticBezierTo(mid.dx, mid.dy, end.dx, end.dy);
        }
        canvas.drawPath(path..close(), fill);
    }
  }

  @override
  bool shouldRepaint(MedalPainter old) =>
      old.medal.key != medal.key ||
      old.color != color ||
      old.ink != ink ||
      old.flat != flat ||
      old.shine != shine;
}
