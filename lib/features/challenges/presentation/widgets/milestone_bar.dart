import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/app_tokens.dart';

/// Barra de progreso con sus hitos marcados y numerados.
class MilestoneBar extends StatelessWidget {
  final int value;
  final int length;
  final List<int> milestones;
  final Color color;

  const MilestoneBar({
    super.key,
    required this.value,
    required this.length,
    required this.milestones,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final scaler = MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.4);
    return ExcludeSemantics(
      child: TweenAnimationBuilder<double>(
        tween: Tween(end: value / length),
        duration: AppMotion.of(context, AppMotion.fill),
        curve: AppMotion.curve,
        builder: (_, f, _) => CustomPaint(
          size: Size(double.infinity, 22 + scaler.scale(18)),
          painter: _MilestonePainter(
            fraction: f,
            length: length,
            milestones: milestones,
            color: color,
            track: scheme.surfaceContainerHighest,
            mark: visibleOn(scheme.surfaceContainerHighest, scheme.onSurface),
            label: scheme.onSurfaceVariant,
            strong: scheme.onSurface,
            scaler: scaler,
          ),
        ),
      ),
    );
  }
}

class _MilestonePainter extends CustomPainter {
  final double fraction;
  final int length;
  final List<int> milestones;
  final Color color;
  final Color track;
  final Color mark;
  final Color label;
  final Color strong;
  final TextScaler scaler;

  _MilestonePainter({
    required this.fraction,
    required this.length,
    required this.milestones,
    required this.color,
    required this.track,
    required this.mark,
    required this.label,
    required this.strong,
    required this.scaler,
  });

  @override
  void paint(Canvas canvas, Size size) {
    const h = 16.0;
    final bar = Offset.zero & Size(size.width, h);
    const radius = Radius.circular(h / 2);
    canvas.drawRRect(
      RRect.fromRectAndRadius(bar, radius),
      Paint()..color = track,
    );
    canvas.save();
    canvas.clipRRect(RRect.fromRectAndRadius(bar, radius));
    if (fraction > 0) {
      final w = (size.width * fraction.clamp(0.0, 1.0)).clamp(h, size.width);
      canvas.drawRRect(
        RRect.fromRectAndRadius(Offset.zero & Size(w, h), radius),
        Paint()..color = color,
      );
    }
    canvas.restore();

    for (final m in milestones) {
      final end = m == length;
      final x = end ? size.width - h / 2 : size.width * m / length - h / 2;
      final reached = fraction * length >= m - 0.001;
      canvas.drawCircle(
        Offset(x, h / 2),
        3,
        Paint()..color = reached ? AppColors.ink : mark,
      );
      final text = TextPainter(
        text: TextSpan(
          text: '$m',
          style: TextStyle(
            fontFamily: AppTheme.fontFamily,
            fontSize: 13,
            fontWeight: reached || end ? FontWeight.w700 : FontWeight.w500,
            color: reached || end ? strong : label,
          ),
        ),
        textScaler: scaler,
        textDirection: TextDirection.ltr,
      )..layout();
      final left = (x - text.width / 2).clamp(0.0, size.width - text.width);
      text.paint(canvas, Offset(left, h + 5));
    }
  }

  @override
  bool shouldRepaint(_MilestonePainter old) =>
      old.fraction != fraction ||
      old.length != length ||
      old.color != color ||
      old.track != track ||
      old.scaler != scaler;
}
