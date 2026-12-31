import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Capa de confeti que no estorba los toques. Se dispara con
/// `key.currentState?.play()`; con "Reducir movimiento" no hace nada.
class ConfettiBurst extends StatefulWidget {
  final List<Color> colors;

  const ConfettiBurst({super.key, required this.colors});

  @override
  State<ConfettiBurst> createState() => ConfettiBurstState();
}

class ConfettiBurstState extends State<ConfettiBurst>
    with SingleTickerProviderStateMixin {
  static const _pieces = 110;

  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2200),
  );
  List<_Piece> _burst = const [];

  bool get isPlaying => _controller.isAnimating;

  void play() {
    if (MediaQuery.disableAnimationsOf(context)) return;
    final rnd = math.Random();
    _burst = [
      for (var i = 0; i < _pieces; i++)
        _Piece.random(rnd, widget.colors[i % widget.colors.length]),
    ];
    _controller.forward(from: 0);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: ExcludeSemantics(
      child: RepaintBoundary(
        child: AnimatedBuilder(
          animation: _controller,
          builder: (_, _) => _controller.isAnimating
              ? CustomPaint(
                  size: Size.infinite,
                  painter: _ConfettiPainter(_burst, _controller.value),
                )
              : const SizedBox.expand(),
        ),
      ),
    ),
  );
}

class _Piece {
  final Color color;
  final bool fromLeft;

  /// Velocidad inicial, en fracciones del ancho / alto por animación.
  final double vx;
  final double vy;
  final double size;
  final double spin;
  final double phase;

  const _Piece({
    required this.color,
    required this.fromLeft,
    required this.vx,
    required this.vy,
    required this.size,
    required this.spin,
    required this.phase,
  });

  factory _Piece.random(math.Random r, Color color) => _Piece(
    color: color,
    fromLeft: r.nextBool(),
    vx: 0.15 + r.nextDouble() * 0.95,
    vy: 0.9 + r.nextDouble() * 1.1,
    size: 7 + r.nextDouble() * 7,
    spin: 4 + r.nextDouble() * 10,
    phase: r.nextDouble() * math.pi * 2,
  );
}

/// Dos cañones desde las esquinas de abajo, con gravedad.
class _ConfettiPainter extends CustomPainter {
  final List<_Piece> pieces;
  final double t;

  _ConfettiPainter(this.pieces, this.t);

  @override
  void paint(Canvas canvas, Size size) {
    final fade = t < 0.75 ? 1.0 : (1 - t) / 0.25;
    final paint = Paint();
    for (final p in pieces) {
      final dx = p.vx * (1 - math.exp(-2.2 * t)) * size.width;
      final x = p.fromLeft ? dx : size.width - dx;
      final y =
          size.height * 0.85 - (p.vy * t * 1.6 - 1.75 * t * t) * size.height;
      final angle = p.phase + p.spin * t;
      canvas
        ..save()
        ..translate(x, y)
        ..rotate(angle);
      // El giro en el eje vertical aplana la pieza, como papel real.
      final h = p.size * 0.6 * math.cos(angle * 1.7).abs() + 1;
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(center: Offset.zero, width: p.size, height: h),
          const Radius.circular(2),
        ),
        paint..color = p.color.withValues(alpha: fade),
      );
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_ConfettiPainter old) => old.t != t;
}
