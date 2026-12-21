import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../l10n/l10n_x.dart';
import '../../../../shared/widgets/content_width.dart';
import '../../../../shared/widgets/empty_state.dart';
import '../habit_style.dart';
import '../providers/habit_stats_providers.dart';
import '../providers/habits_controller.dart';
import '../widgets/habit_heatmap.dart';
import '../widgets/habit_stats_section.dart';

/// Resumen del año: un bloque por hábito con su % y su heatmap.
class HabitStatsScreen extends ConsumerStatefulWidget {
  const HabitStatsScreen({super.key});

  @override
  ConsumerState<HabitStatsScreen> createState() => _HabitStatsScreenState();
}

class _HabitStatsScreenState extends ConsumerState<HabitStatsScreen> {
  /// null = año actual.
  int? _year;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final today = ref.watch(todayProvider);
    final years = ref.watch(habitStatsYearsProvider);
    final year = _year ?? today.year;
    final summaries = ref.watch(habitYearSummariesProvider(year));

    return Scaffold(
      appBar: AppBar(title: Text(l.habitStatsTitle)),
      body: ContentWidth(
        maxWidth: 900,
        child: Column(
          children: [
            _YearSelector(
              year: year,
              canGoBack: year > years.first,
              canGoForward: year < years.last,
              onChanged: (y) => setState(() => _year = y),
            ),
            Expanded(
              child: summaries.when(
                loading: () => const Center(child: CircularProgressIndicator()),
                error: (_, _) => EmptyState(
                  icon: Icons.error_outline,
                  title: l.errorGeneric,
                ),
                data: (list) {
                  if (list.isEmpty) {
                    return EmptyState(
                      icon: Icons.insights_outlined,
                      title: l.habitsEmpty,
                      subtitle: l.habitsEmptyHint,
                    );
                  }
                  return ListView.separated(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                    itemCount: list.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 12),
                    itemBuilder: (_, i) =>
                        _HabitYearBlock(summary: list[i], today: today),
                  );
                },
              ),
            ),
          ],
        ),
      ),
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
            width: 72,
            child: Text(
              '$year',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleLarge,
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

  const _HabitYearBlock({required this.summary, required this.today});

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final theme = Theme.of(context);
    final habit = summary.habit;
    final color = Color(habit.color);

    return Card(
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 12, 12, 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                CircleAvatar(
                  radius: 16,
                  backgroundColor: color.withValues(alpha: 0.18),
                  child: Icon(habitIconFor(habit.icon), size: 18, color: color),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    habit.name,
                    style: theme.textTheme.titleMedium,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const SizedBox(width: 8),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      formatCompletion(summary.completion),
                      style: theme.textTheme.titleMedium?.copyWith(
                        color: color,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      l.habitYearCompletion(summary.year),
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.outline,
                      ),
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 12),
            HabitHeatmap(
              year: summary.year,
              today: today,
              levels: summary.levels,
              color: color,
            ),
          ],
        ),
      ),
    );
  }
}
