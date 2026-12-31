import 'package:flutter/material.dart';
import 'package:intl/intl.dart' show DateFormat;

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_tokens.dart';
import '../../../../l10n/l10n_x.dart';
import '../../../../shared/widgets/section_card.dart';
import '../../../habits/data/tables.dart';
import '../../../habits/domain/habit_stats.dart';
import '../../../habits/presentation/widgets/habit_streak_badge.dart';
import '../../domain/stats_report.dart';
import 'stats_bar_chart.dart';

/// % grande, comparación con el periodo anterior y cumplidas / no cumplidas.
class CompletionCard extends StatelessWidget {
  final StatsReport report;
  final Color color;

  const CompletionCard({super.key, required this.report, required this.color});

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    final c = report.current;
    final percent = c.percent;
    final before = report.previous.percent;

    if (percent == null) {
      return SectionCard(
        title: l.statsCompletion,
        children: [_Hint(l.statsNoData)],
      );
    }
    return SectionCard(
      title: l.statsCompletion,
      children: [
        Row(
          children: [
            Flexible(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  '$percent%',
                  style: theme.textTheme.displaySmall?.copyWith(
                    fontSize: 52,
                    height: 1,
                    color: readableOn(
                      color,
                      theme.colorScheme.surfaceContainerLow,
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              flex: 2,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (report.delta case final delta?) _DeltaBadge(delta),
                  const SizedBox(height: 4),
                  Text(
                    before == null
                        ? l.statsNoPrevious
                        : l.statsPrevious(before),
                    style: theme.textTheme.bodySmall?.copyWith(color: muted),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 18),
        StatsProgressBar(fraction: c.fraction!, color: color),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: Text(
                l.statsDone(c.done),
                style: theme.textTheme.labelLarge,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                l.statsMissed(c.missed),
                textAlign: TextAlign.end,
                style: theme.textTheme.labelLarge?.copyWith(color: muted),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

/// "↑ 19%" verde, "↓ 5%" rojo o "Igual".
class _DeltaBadge extends StatelessWidget {
  final int delta;

  const _DeltaBadge(this.delta);

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final color = delta > 0
        ? AppColors.success
        : (delta < 0 ? scheme.error : scheme.onSurfaceVariant);
    final background = Color.alphaBlend(
      color.withValues(alpha: 0.16),
      scheme.surfaceContainerLow,
    );
    return Semantics(
      label: delta == 0
          ? l.statsDeltaSame
          : (delta > 0 ? l.statsDeltaUp(delta) : l.statsDeltaDown(-delta)),
      excludeSemantics: true,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: ShapeDecoration(
          color: background,
          shape: const StadiumBorder(),
        ),
        child: Text(
          delta == 0
              ? l.statsDeltaSame
              : '${delta > 0 ? '↑' : '↓'} ${delta.abs()}%',
          style: theme.textTheme.labelLarge?.copyWith(
            color: readableOn(color, background),
            fontWeight: FontWeight.w800,
          ),
        ),
      ),
    );
  }
}

/// Barra horizontal 0–1 sobre un riel.
class StatsProgressBar extends StatelessWidget {
  final double fraction;
  final Color color;

  const StatsProgressBar({
    super.key,
    required this.fraction,
    required this.color,
  });

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: ClipRRect(
      borderRadius: BorderRadius.circular(8),
      child: ColoredBox(
        color: Theme.of(context).colorScheme.surfaceContainerHighest,
        child: SizedBox(
          height: 14,
          width: double.infinity,
          child: TweenAnimationBuilder<double>(
            tween: Tween(end: fraction.clamp(0.0, 1.0)),
            duration: AppMotion.of(context, AppMotion.fill),
            curve: AppMotion.curve,
            builder: (_, f, _) => FractionallySizedBox(
              alignment: Alignment.centerLeft,
              widthFactor: f,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: color,
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

/// Racha actual, mejor y cuánto falta para igualarla.
class StreakCard extends StatelessWidget {
  final HabitStreaks streaks;

  /// Semanal: la racha se cuenta en semanas.
  final HabitPeriod period;
  final Color color;

  /// Con "Todos" se explica qué cuenta la racha.
  final bool global;

  const StreakCard({
    super.key,
    required this.streaks,
    required this.period,
    required this.color,
    required this.global,
  });

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    final best = streaks.best;
    final left = best - streaks.current;

    Widget stat(String label, String value, TextStyle? style) => Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(value, style: style),
          const SizedBox(height: 2),
          Text(label, style: theme.textTheme.bodySmall?.copyWith(color: muted)),
        ],
      ),
    );

    return SectionCard(
      title: l.statsStreak,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            stat(
              l.habitCurrentStreak,
              '🔥 ${habitStreakText(l, period, streaks.current)}',
              theme.textTheme.headlineSmall?.copyWith(
                fontWeight: FontWeight.w800,
              ),
            ),
            stat(
              l.habitBestStreak,
              habitStreakText(l, period, best),
              theme.textTheme.titleLarge,
            ),
          ],
        ),
        const SizedBox(height: 16),
        StatsProgressBar(
          fraction: best == 0 ? 0 : streaks.current / best,
          color: color,
        ),
        const SizedBox(height: 10),
        Text(
          best == 0
              ? l.statsStreakNone
              : left == 0
              ? l.statsStreakRecord
              : (period == HabitPeriod.weekly
                    ? l.statsStreakLeftWeeks(left)
                    : l.statsStreakLeftDays(left)),
          style: theme.textTheme.labelLarge,
        ),
        if (global) ...[
          const SizedBox(height: 2),
          Text(
            l.statsStreakGlobalHint,
            style: theme.textTheme.bodySmall?.copyWith(color: muted),
          ),
        ],
      ],
    );
  }
}

/// Barras de lunes a domingo, con el mejor y el peor día.
class WeekdayCard extends StatelessWidget {
  final WeekdayPattern pattern;
  final Color color;

  /// El filtro es un hábito semanal: no tiene patrón por día.
  final bool weekly;

  const WeekdayCard({
    super.key,
    required this.pattern,
    required this.color,
    required this.weekly,
  });

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    if (weekly || !pattern.hasData) {
      return SectionCard(
        title: l.statsWeekdays,
        children: [_Hint(weekly ? l.statsWeekdaysDailyOnly : l.statsNoData)],
      );
    }

    final locale = Localizations.localeOf(context).toString();
    // 5 de enero de 2026 es lunes.
    String name(String format, int i) =>
        DateFormat(format, locale).format(DateTime(2026, 1, 5 + i));
    String percent(int i) => switch (pattern.days[i].percent) {
      final p? => '$p%',
      null => '—',
    };
    String names(Iterable<int> days, String format) {
      final text = days.map((i) => name(format, i)).join(', ');
      return text[0].toUpperCase() + text.substring(1);
    }

    final best = pattern.best;
    final hardest = pattern.hardest;

    return SectionCard(
      title: l.statsWeekdays,
      children: [
        StatsBarChart(
          color: color,
          semanticLabel: [
            for (var i = 0; i < 7; i++) '${name('EEEE', i)} ${percent(i)}',
          ].join(', '),
          bars: [
            for (var i = 0; i < 7; i++)
              StatsBar(
                value: pattern.days[i].fraction,
                valueLabel: percent(i),
                label: name('EEEEE', i),
                tone: best.contains(i)
                    ? BarTone.strong
                    : (i == hardest ? BarTone.weak : BarTone.normal),
              ),
          ],
        ),
        if (hardest != null) ...[
          const SizedBox(height: 14),
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: _MiniCard(
                    label: l.statsBestDays,
                    // Con varios empatados no cabe el nombre completo.
                    value: names(best, best.length > 1 ? 'EEE' : 'EEEE'),
                    detail: percent(best.first),
                    color: color,
                    filled: true,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _MiniCard(
                    label: l.statsHardestDay,
                    value: names([hardest], 'EEEE'),
                    detail: percent(hardest),
                    color: color,
                    filled: false,
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

/// Mejor / peor día. El cuadrito repite el estilo de su barra.
class _MiniCard extends StatelessWidget {
  final String label;
  final String value;
  final String detail;
  final Color color;
  final bool filled;

  const _MiniCard({
    required this.label,
    required this.value,
    required this.detail,
    required this.color,
    required this.filled,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    return MergeSemantics(
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: theme.colorScheme.surfaceContainerHigh,
          borderRadius: AppRadii.tileAll,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 12,
                  height: 12,
                  decoration: BoxDecoration(
                    color: filled ? color : null,
                    border: Border.all(color: color, width: 2),
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
                const SizedBox(width: 7),
                Expanded(
                  child: Text(
                    label,
                    style: theme.textTheme.bodySmall?.copyWith(color: muted),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(value, style: theme.textTheme.titleMedium),
            Text(
              detail,
              style: theme.textTheme.labelMedium?.copyWith(color: muted),
            ),
          ],
        ),
      ),
    );
  }
}

/// Reparto por franja y hora pico.
class TimeOfDayCard extends StatelessWidget {
  final TimePattern? pattern;
  final Color color;

  const TimeOfDayCard({super.key, required this.pattern, required this.color});

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final theme = Theme.of(context);
    final p = pattern;
    if (p == null) {
      return SectionCard(
        title: l.statsTimes,
        children: [_Hint(l.statsTimesEmpty)],
      );
    }

    String label(DaySlot s) => switch (s) {
      DaySlot.night => l.statsSlotNight,
      DaySlot.morning => l.habitMomentMorning,
      DaySlot.afternoon => l.habitMomentAfternoon,
      DaySlot.evening => l.habitMomentEvening,
    };
    final most = p.counts.values.reduce((a, b) => a > b ? a : b);
    int percent(DaySlot s) => (p.counts[s]! * 100 / p.total).round();
    final peak = MaterialLocalizations.of(context).formatTimeOfDay(
      TimeOfDay(hour: p.peakHour, minute: 0),
      alwaysUse24HourFormat: MediaQuery.alwaysUse24HourFormatOf(context),
    );

    return SectionCard(
      title: l.statsTimes,
      children: [
        Text(
          l.statsPeakHour,
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        Text(peak, style: theme.textTheme.headlineSmall),
        const SizedBox(height: 10),
        StatsBarChart(
          color: color,
          barWidth: 44,
          semanticLabel: [
            for (final s in DaySlot.values) '${label(s)} ${percent(s)}%',
          ].join(', '),
          bars: [
            for (final s in DaySlot.values)
              StatsBar(
                // La franja más alta llena la gráfica.
                value: p.counts[s]! / most,
                valueLabel: '${percent(s)}%',
                label: label(s),
                sublabel: '${s.index * 6}–${s.index * 6 + 6} h',
                tone: p.counts[s] == most ? BarTone.strong : BarTone.normal,
              ),
          ],
        ),
      ],
    );
  }
}

class _Hint extends StatelessWidget {
  final String text;

  const _Hint(this.text);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Text(
      text,
      style: theme.textTheme.bodyMedium?.copyWith(
        color: theme.colorScheme.onSurfaceVariant,
      ),
    );
  }
}
