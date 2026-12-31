import 'package:flutter/material.dart';
import 'package:intl/intl.dart' show DateFormat;

import '../../../../l10n/l10n_x.dart';
import '../../../../shared/utils/day_key.dart';
import '../../domain/habit_progress.dart';
import '../../domain/habit_stats.dart';

/// Opacidad del color del hábito por nivel (0 no se usa: es gris).
const List<double> _levelAlpha = [0, 0.3, 0.5, 0.75, 1];

const double _cell = 13;
const double _gap = 3;
const double _step = _cell + _gap;
const double _monthLabelHeight = 16;
const double _weekdayLabelWidth = 20;

/// Heatmap tipo GitHub de un año: 7 filas (lun–dom) x ~53 columnas
/// (semanas). Todo se pinta con un solo CustomPainter, sin un widget por
/// celda. Arranca con el scroll mostrando la semana actual.
class HabitHeatmap extends StatefulWidget {
  final int year;

  /// Hoy a medianoche (para saber qué días son futuros).
  final DateTime today;

  /// "yyyy-MM-dd" -> nivel 1–4. Los días que no vienen son "sin datos".
  final Map<String, int> levels;

  final Color color;

  /// Muestra "Menos ▢▢▢▢▢ Más" debajo.
  final bool showLegend;

  const HabitHeatmap({
    super.key,
    required this.year,
    required this.today,
    required this.levels,
    required this.color,
    this.showLegend = false,
  });

  @override
  State<HabitHeatmap> createState() => _HabitHeatmapState();
}

class _HabitHeatmapState extends State<HabitHeatmap> {
  final _scroll = ScrollController();

  @override
  void initState() {
    super.initState();
    _scrollToToday();
  }

  @override
  void didUpdateWidget(HabitHeatmap old) {
    super.didUpdateWidget(old);
    if (old.year != widget.year) _scrollToToday();
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  /// Años pasados: al final (diciembre). Año actual: la semana de hoy a la
  /// derecha, con una semana de aire. Años futuros: al inicio.
  void _scrollToToday() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scroll.hasClients) return;
      final pos = _scroll.position;
      final double target;
      if (widget.year < widget.today.year) {
        target = pos.maxScrollExtent;
      } else if (widget.year > widget.today.year) {
        target = 0;
      } else {
        final col = heatmapColumnOf(widget.today);
        target = (col + 2) * _step - pos.viewportDimension;
      }
      _scroll.jumpTo(target.clamp(0, pos.maxScrollExtent));
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final locale = Localizations.localeOf(context).toString();
    final labelStyle = theme.textTheme.labelSmall!.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
      fontSize: 11,
    );
    final empty = theme.colorScheme.onSurface.withValues(alpha: 0.08);
    final future = theme.colorScheme.onSurface.withValues(alpha: 0.035);

    final columns = heatmapColumns(widget.year);
    final width = columns * _step - _gap;
    const height = _monthLabelHeight + 7 * _step - _gap;

    // Lun, mié y vie, como GitHub (formato "angosto": L, X, V / M, W, F).
    final narrow = DateFormat('EEEEE', locale);
    final monday = weekStart(widget.today);
    String weekday(int i) =>
        narrow.format(DateTime(monday.year, monday.month, monday.day + i));

    final grid = Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: _weekdayLabelWidth,
          height: height,
          child: Stack(
            children: [
              for (final i in const [0, 2, 4])
                Positioned(
                  top: _monthLabelHeight + i * _step,
                  height: _cell,
                  child: Center(child: Text(weekday(i), style: labelStyle)),
                ),
            ],
          ),
        ),
        Expanded(
          child: SingleChildScrollView(
            controller: _scroll,
            scrollDirection: Axis.horizontal,
            child: CustomPaint(
              size: Size(width, height),
              painter: _HeatmapPainter(
                year: widget.year,
                today: widget.today,
                levels: widget.levels,
                color: widget.color,
                emptyColor: empty,
                futureColor: future,
                monthFormat: DateFormat.MMM(locale),
                labelStyle: labelStyle,
                textDirection: Directionality.of(context),
              ),
            ),
          ),
        ),
      ],
    );

    if (!widget.showLegend) return ExcludeSemantics(child: grid);

    final l = context.l10n;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.end,
      mainAxisSize: MainAxisSize.min,
      children: [
        ExcludeSemantics(child: grid),
        const SizedBox(height: 6),
        ExcludeSemantics(
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(l.habitHeatmapLess, style: labelStyle),
              const SizedBox(width: 4),
              for (var level = 0; level <= heatLevels; level++)
                Container(
                  width: _cell,
                  height: _cell,
                  margin: const EdgeInsets.symmetric(horizontal: _gap / 2),
                  decoration: BoxDecoration(
                    color: level == 0
                        ? empty
                        : widget.color.withValues(alpha: _levelAlpha[level]),
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              const SizedBox(width: 4),
              Text(l.habitHeatmapMore, style: labelStyle),
            ],
          ),
        ),
      ],
    );
  }
}

/// Columna (semana) de [date] dentro de su año. La columna 0 es la semana
/// que contiene el 1 de enero.
int heatmapColumnOf(DateTime date) {
  // Días desde el lunes de la semana del 1 de enero. En UTC para que el
  // cambio de horario no mueva la cuenta.
  final first = weekStart(DateTime(date.year));
  final a = DateTime.utc(first.year, first.month, first.day);
  final b = DateTime.utc(date.year, date.month, date.day);
  return b.difference(a).inDays ~/ 7;
}

/// Número de columnas (semanas) del año: 53 o 54.
int heatmapColumns(int year) => heatmapColumnOf(DateTime(year, 12, 31)) + 1;

class _HeatmapPainter extends CustomPainter {
  final int year;
  final DateTime today;
  final Map<String, int> levels;
  final Color color;
  final Color emptyColor;
  final Color futureColor;
  final DateFormat monthFormat;
  final TextStyle labelStyle;
  final TextDirection textDirection;

  _HeatmapPainter({
    required this.year,
    required this.today,
    required this.levels,
    required this.color,
    required this.emptyColor,
    required this.futureColor,
    required this.monthFormat,
    required this.labelStyle,
    required this.textDirection,
  });

  @override
  void paint(Canvas canvas, Size size) {
    _paintMonthLabels(canvas);

    final paint = Paint()..style = PaintingStyle.fill;
    const radius = Radius.circular(4);
    final levelColors = [
      for (final a in _levelAlpha) color.withValues(alpha: a),
    ];

    final jan1 = DateTime(year);
    // Índice del día contando desde el lunes de la semana del 1 de enero:
    // columna = i ~/ 7, fila = i % 7. Se avanza día por día con
    // DateTime(y, m, d + 1) para no depender de horas (DST).
    var i = jan1.weekday - 1;
    for (var d = jan1; d.year == year; d = DateTime(year, d.month, d.day + 1)) {
      final level = levels[dayKey(d)] ?? 0;
      paint.color = d.isAfter(today)
          ? futureColor
          : (level > 0 ? levelColors[level.clamp(1, heatLevels)] : emptyColor);
      final rect = Rect.fromLTWH(
        (i ~/ 7) * _step,
        _monthLabelHeight + (i % 7) * _step,
        _cell,
        _cell,
      );
      canvas.drawRRect(RRect.fromRectAndRadius(rect, radius), paint);
      i++;
    }
  }

  /// Nombre del mes sobre la columna donde cae su día 1 (se salta si se
  /// encimaría con el anterior).
  void _paintMonthLabels(Canvas canvas) {
    var lastEnd = double.negativeInfinity;
    for (var m = 1; m <= 12; m++) {
      final first = DateTime(year, m);
      final x = heatmapColumnOf(first) * _step;
      if (x < lastEnd) continue;
      var text = monthFormat.format(first);
      if (text.endsWith('.')) text = text.substring(0, text.length - 1);
      final tp = TextPainter(
        text: TextSpan(text: text, style: labelStyle),
        textDirection: textDirection,
        maxLines: 1,
      )..layout();
      tp.paint(canvas, Offset(x, (_monthLabelHeight - tp.height) / 2 - 1));
      lastEnd = x + tp.width + 4;
      tp.dispose();
    }
  }

  @override
  bool shouldRepaint(_HeatmapPainter old) =>
      old.year != year ||
      old.today != today ||
      old.levels != levels ||
      old.color != color ||
      old.emptyColor != emptyColor ||
      old.futureColor != futureColor ||
      old.labelStyle != labelStyle ||
      old.monthFormat.locale != monthFormat.locale;
}
