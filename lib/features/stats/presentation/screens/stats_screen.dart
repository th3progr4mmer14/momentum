import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/router/app_routes.dart';
import '../../../../l10n/l10n_x.dart';
import '../../../../shared/widgets/content_width.dart';
import '../../../../shared/widgets/empty_state.dart';
import '../../../../shared/widgets/page_header.dart';
import '../../../../shared/widgets/pill_selector.dart';
import '../../../../shared/widgets/soon_art.dart';
import '../../../habits/data/tables.dart';
import '../../../habits/presentation/habit_style.dart';
import '../../../habits/presentation/providers/habits_controller.dart';
import '../../../habits/presentation/widgets/year_summary_section.dart';
import '../../domain/stats_report.dart';
import '../providers/stats_providers.dart';
import '../widgets/stats_cards.dart';

/// Pestaña Estadísticas: cumplimiento, racha, patrones y resumen del año.
class StatsScreen extends ConsumerWidget {
  const StatsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final habits = ref.watch(activeHabitsProvider);
    final report = ref.watch(statsReportProvider);
    final bottom = MediaQuery.paddingOf(context).bottom;
    final failed = habits.hasError || report.hasError;
    final list = habits.value;
    final data = report.value;

    final Widget body;
    if (failed) {
      body = EmptyState(icon: Icons.error_outline, title: l.errorGeneric);
    } else if (list != null && list.isEmpty) {
      body = Padding(
        padding: EdgeInsets.only(bottom: bottom),
        child: EmptyState(
          icon: Icons.bar_chart_rounded,
          illustration: const SoonArt.bars(colors: habitColors),
          title: l.habitsEmpty,
          subtitle: l.statsEmptyHint,
          action: FilledButton.icon(
            onPressed: () => context.push(AppRoutes.habitNew),
            icon: const Icon(Icons.add_rounded),
            label: Text(l.habitCreateFirst),
          ),
        ),
      );
    } else if (list == null || data == null) {
      body = const Center(child: CircularProgressIndicator());
    } else {
      body = _StatsList(report: data, bottom: bottom);
    }

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: ContentWidth(
          maxWidth: 760,
          child: Column(
            children: [
              PageHeader(title: l.navStats),
              Expanded(child: body),
            ],
          ),
        ),
      ),
    );
  }
}

class _StatsList extends ConsumerWidget {
  final StatsReport report;
  final double bottom;

  const _StatsList({required this.report, required this.bottom});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final habit = ref.watch(statsHabitProvider);
    final weekly = habit?.period == HabitPeriod.weekly;
    final color = habit == null
        ? Theme.of(context).colorScheme.tertiary
        : habitColorFor(habit.color);

    const gap = SizedBox(height: 12);
    return ListView(
      padding: EdgeInsets.only(top: 4, bottom: bottom + 24),
      children: [
        const _Filters(),
        const SizedBox(height: 16),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              CompletionCard(report: report, color: color),
              gap,
              StreakCard(
                streaks: report.streaks,
                period: habit?.period ?? HabitPeriod.daily,
                color: color,
                global: habit == null,
              ),
              gap,
              WeekdayCard(
                pattern: report.weekdays,
                color: color,
                weekly: weekly,
              ),
              gap,
              TimeOfDayCard(pattern: report.times, color: color),
              const SizedBox(height: 28),
              Text(
                l.habitStatsTitle,
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 4),
              YearSummarySection(habitId: habit?.id),
            ],
          ),
        ),
      ],
    );
  }
}

/// Periodo y filtro por hábito.
class _Filters extends ConsumerWidget {
  const _Filters();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final ctrl = ref.read(statsSelectionProvider.notifier);
    final habits = ref.watch(activeHabitsProvider).value ?? const [];
    final largeText = MediaQuery.textScalerOf(context).scale(10) > 13;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: PillSelector<StatsPeriod>(
            columns: largeText ? 2 : 4,
            options: [
              PillOption(StatsPeriod.week, l.statsPeriodDays(7)),
              PillOption(StatsPeriod.month, l.statsPeriodDays(28)),
              PillOption(StatsPeriod.quarter, l.statsPeriodQuarter),
              PillOption(StatsPeriod.year, l.statsPeriodYear),
            ],
            selected: ref.watch(statsSelectionProvider.select((s) => s.period)),
            onChanged: ctrl.setPeriod,
          ),
        ),
        const SizedBox(height: 10),
        PillSelector<int?>.scroll(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          options: [
            PillOption(null, l.statsAll),
            for (final h in habits)
              PillOption(
                h.id,
                h.name,
                habitIconFor(h.icon),
                habitColorFor(h.color),
              ),
          ],
          selected: ref.watch(statsHabitProvider.select((h) => h?.id)),
          onChanged: ctrl.setHabit,
        ),
      ],
    );
  }
}
