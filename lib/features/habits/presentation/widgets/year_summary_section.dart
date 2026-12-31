import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../l10n/l10n_x.dart';
import '../../../../shared/widgets/icon_badge.dart';
import '../../../../shared/widgets/section_card.dart';
import '../habit_style.dart';
import '../providers/habit_stats_providers.dart';
import '../providers/habits_controller.dart';
import 'habit_heatmap.dart';
import 'habit_stats_section.dart';

/// Resumen del año: selector de año y un bloque por hábito con su % y su
/// heatmap. No desliza por su cuenta: va dentro de la lista de quien lo usa.
class YearSummarySection extends ConsumerStatefulWidget {
  /// Solo este hábito; null = todos.
  final int? habitId;

  const YearSummarySection({super.key, this.habitId});

  @override
  ConsumerState<YearSummarySection> createState() => _YearSummarySectionState();
}

class _YearSummarySectionState extends ConsumerState<YearSummarySection> {
  /// null = año actual.
  int? _year;

  @override
  Widget build(BuildContext context) {
    final today = ref.watch(todayProvider);
    final years = ref.watch(habitStatsYearsProvider);
    final year = _year ?? today.year;
    final summaries =
        ref.watch(habitYearSummariesProvider(year)).value ?? const [];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _YearSelector(
          year: year,
          canGoBack: year > years.first,
          canGoForward: year < years.last,
          onChanged: (y) => setState(() => _year = y),
        ),
        for (final (i, s)
            in summaries
                .where(
                  (s) => widget.habitId == null || s.habit.id == widget.habitId,
                )
                .indexed) ...[
          if (i > 0) const SizedBox(height: 12),
          _HabitYearBlock(key: ValueKey(s.habit.id), summary: s, today: today),
        ],
      ],
    );
  }
}

class _YearSelector extends StatelessWidget {
  final int year;
  final bool canGoBack;
  final bool canGoForward;
  final ValueChanged<int> onChanged;

  const _YearSelector({
    required this.year,
    required this.canGoBack,
    required this.canGoForward,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          IconButton(
            tooltip: l.habitPrevYear,
            icon: const Icon(Icons.chevron_left),
            onPressed: canGoBack ? () => onChanged(year - 1) : null,
          ),
          SizedBox(
            width: 88,
            child: Text(
              '$year',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.headlineSmall,
            ),
          ),
          IconButton(
            tooltip: l.habitNextYear,
            icon: const Icon(Icons.chevron_right),
            onPressed: canGoForward ? () => onChanged(year + 1) : null,
          ),
        ],
      ),
    );
  }
}

class _HabitYearBlock extends StatelessWidget {
  final HabitYearSummary summary;
  final DateTime today;

  const _HabitYearBlock({
    super.key,
    required this.summary,
    required this.today,
  });

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final theme = Theme.of(context);
    final habit = summary.habit;
    final color = habitColorFor(habit.color);

    return SectionCard(
      children: [
        Row(
          children: [
            IconBadge(icon: habitIconFor(habit.icon), color: color),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                habit.name,
                style: theme.textTheme.titleMedium,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            const SizedBox(width: 8),
            // Con texto grande, la leyenda baja de línea.
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 150),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    formatCompletion(summary.completion),
                    style: theme.textTheme.titleLarge?.copyWith(
                      color: readableOn(
                        color,
                        theme.colorScheme.surfaceContainerLow,
                      ),
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  Text(
                    l.habitYearCompletion(summary.year),
                    textAlign: TextAlign.end,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        HabitHeatmap(
          year: summary.year,
          today: today,
          levels: summary.levels,
          color: color,
        ),
      ],
    );
  }
}
