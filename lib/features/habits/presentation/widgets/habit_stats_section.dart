import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../l10n/l10n_x.dart';
import '../../../../shared/widgets/section_card.dart';
import '../habit_style.dart';
import '../providers/habit_stats_providers.dart';
import '../providers/habits_controller.dart';
import 'habit_heatmap.dart';
import 'habit_streak_badge.dart';

/// "62%" o "—" si aún no hay periodos transcurridos.
String formatCompletion(double? fraction) =>
    fraction == null ? '—' : '${(fraction * 100).round()}%';

/// Detalle de un hábito: racha actual, mejor racha, % del año y heatmap.
class HabitStatsSection extends ConsumerWidget {
  final int habitId;

  const HabitStatsSection({super.key, required this.habitId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final summary = ref.watch(habitDetailSummaryProvider(habitId));
    if (summary == null) return const SizedBox.shrink();

    final l = context.l10n;
    final habit = summary.habit;
    final color = habitColorFor(habit.color);
    final scheme = Theme.of(context).colorScheme;
    final current = summary.streaks.current;

    return SectionCard(
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: _Stat(
                label: l.habitCurrentStreak,
                value: current > 0
                    ? '🔥 ${habitStreakText(l, habit.period, current)}'
                    : habitStreakText(l, habit.period, 0),
              ),
            ),
            Expanded(
              child: _Stat(
                label: l.habitBestStreak,
                value: habitStreakText(l, habit.period, summary.streaks.best),
              ),
            ),
            Expanded(
              child: _Stat(
                label: l.habitYearCompletion(summary.year),
                value: formatCompletion(summary.completion),
                valueColor: readableOn(color, scheme.surfaceContainerLow),
              ),
            ),
          ],
        ),
        const SizedBox(height: 18),
        HabitHeatmap(
          year: summary.year,
          today: ref.watch(todayProvider),
          levels: summary.levels,
          color: color,
          showLegend: true,
        ),
      ],
    );
  }
}

class _Stat extends StatelessWidget {
  final String label;
  final String value;
  final Color? valueColor;

  const _Stat({required this.label, required this.value, this.valueColor});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          value,
          style: theme.textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.w800,
            color: valueColor,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          label,
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}
