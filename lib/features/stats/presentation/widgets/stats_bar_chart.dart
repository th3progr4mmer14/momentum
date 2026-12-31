import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';

import '../../../../core/theme/app_tokens.dart';

enum BarTone { normal, strong, weak }

class StatsBar {
  /// 0–1, o null si no hay datos (sin barra).
  final double? value;
  final String valueLabel;
  final String label;
  final String? sublabel;
  final BarTone tone;

  const StatsBar({
    required this.value,
    required this.valueLabel,
    required this.label,
    this.sublabel,
    this.tone = BarTone.normal,
  });
}

/// Barras con su valor encima. [BarTone.strong] va en color sólido, lo normal
/// atenuado y [BarTone.weak] solo con contorno: se distinguen sin depender
/// del matiz.
class StatsBarChart extends StatelessWidget {
  final List<StatsBar> bars;
  final Color color;
  final double barWidth;

  /// Lo que lee un lector de pantalla en lugar de la gráfica.
  final String semanticLabel;

  static const double _plotHeight = 150;
  static const double _maxY = 1.2;

  const StatsBarChart({
    super.key,
    required this.bars,
    required this.color,
    required this.semanticLabel,
    this.barWidth = 26,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final surface = scheme.surfaceContainerLow;
    // fl_chart estira las barras más bajas que sus esquinas: en esas se
    // reduce el radio para que la altura siga siendo la del dato.
    BorderRadius radiusFor(double value) => BorderRadius.circular(
      math.min(math.min(barWidth / 2, 12), value * _plotHeight / _maxY / 2),
    );
    final scaler = MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.3);
    final hasSub = bars.any((b) => b.sublabel != null);
    final labelHeight = scaler.scale(hasSub ? 38 : 24);

    Color fill(BarTone tone) => switch (tone) {
      BarTone.strong => color,
      BarTone.normal => Color.lerp(surface, color, 0.5)!,
      BarTone.weak => Color.lerp(surface, color, 0.12)!,
    };

    return Semantics(
      label: semanticLabel,
      excludeSemantics: true,
      child: MediaQuery(
        data: MediaQuery.of(context).copyWith(textScaler: scaler),
        child: SizedBox(
          height: _plotHeight + labelHeight,
          child: BarChart(
            duration: AppMotion.of(context, AppMotion.medium),
            curve: AppMotion.curve,
            BarChartData(
              minY: 0,
              // Aire arriba para el valor de una barra al 100%.
              maxY: _maxY,
              alignment: BarChartAlignment.spaceAround,
              gridData: const FlGridData(show: false),
              borderData: FlBorderData(
                border: Border(
                  bottom: BorderSide(color: scheme.outlineVariant),
                ),
              ),
              barTouchData: BarTouchData(
                enabled: false,
                touchTooltipData: BarTouchTooltipData(
                  getTooltipColor: (_) => Colors.transparent,
                  tooltipPadding: EdgeInsets.zero,
                  tooltipMargin: 4,
                  getTooltipItem: (_, x, _, _) => BarTooltipItem(
                    bars[x].valueLabel,
                    theme.textTheme.labelMedium!.copyWith(
                      color: bars[x].tone == BarTone.normal
                          ? scheme.onSurfaceVariant
                          : scheme.onSurface,
                      fontWeight: bars[x].tone == BarTone.normal
                          ? FontWeight.w500
                          : FontWeight.w800,
                    ),
                  ),
                ),
              ),
              titlesData: FlTitlesData(
                leftTitles: const AxisTitles(),
                topTitles: const AxisTitles(),
                rightTitles: const AxisTitles(),
                bottomTitles: AxisTitles(
                  sideTitles: SideTitles(
                    showTitles: true,
                    reservedSize: labelHeight,
                    getTitlesWidget: (x, _) => _AxisLabel(bars[x.toInt()]),
                  ),
                ),
              ),
              barGroups: [
                for (final (i, bar) in bars.indexed)
                  BarChartGroupData(
                    x: i,
                    showingTooltipIndicators: [0],
                    barRods: [
                      BarChartRodData(
                        toY: bar.value ?? 0,
                        width: barWidth,
                        color: fill(bar.tone),
                        borderRadius: radiusFor(bar.value ?? 0),
                        borderSide:
                            bar.tone == BarTone.weak && (bar.value ?? 0) > 0
                            ? BorderSide(color: color, width: 2)
                            : BorderSide.none,
                      ),
                    ],
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _AxisLabel extends StatelessWidget {
  final StatsBar bar;

  const _AxisLabel(this.bar);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    final strong = bar.tone != BarTone.normal;
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            bar.label,
            maxLines: 1,
            style: theme.textTheme.labelMedium?.copyWith(
              height: 1.1,
              color: strong ? theme.colorScheme.onSurface : muted,
            ),
          ),
          if (bar.sublabel != null)
            Text(
              bar.sublabel!,
              maxLines: 1,
              style: theme.textTheme.labelSmall?.copyWith(
                height: 1.1,
                color: muted,
              ),
            ),
        ],
      ),
    );
  }
}
