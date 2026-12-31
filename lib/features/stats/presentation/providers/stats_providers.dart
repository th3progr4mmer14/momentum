import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/database/app_database.dart';
import '../../../../core/database/database_providers.dart';
import '../../../habits/presentation/providers/habit_stats_providers.dart';
import '../../../habits/presentation/providers/habits_controller.dart';
import '../../domain/stats_report.dart';

/// Lo elegido arriba de la pestaña. [habitId] null = todos los hábitos.
typedef StatsSelection = ({StatsPeriod period, int? habitId});

class StatsSelectionController extends Notifier<StatsSelection> {
  @override
  StatsSelection build() => (period: StatsPeriod.month, habitId: null);

  void setPeriod(StatsPeriod period) =>
      state = (period: period, habitId: state.habitId);

  void setHabit(int? id) => state = (period: state.period, habitId: id);
}

final statsSelectionProvider =
    NotifierProvider<StatsSelectionController, StatsSelection>(
      StatsSelectionController.new,
    );

/// Hábito del filtro; null = todos (o si el elegido ya se archivó o borró).
final statsHabitProvider = Provider<Habit?>((ref) {
  final id = ref.watch(statsSelectionProvider.select((s) => s.habitId));
  if (id == null) return null;
  final habits = ref.watch(activeHabitsProvider).value ?? const <Habit>[];
  return habits.where((h) => h.id == id).firstOrNull;
});

final _allHabitsProvider = StreamProvider<List<Habit>>(
  (ref) => ref.watch(habitsDaoProvider).watchAllHabits(),
);

/// Hábitos (también archivados) con sus registros agrupados. Solo se rehace
/// cuando cambian los datos, no al cambiar de periodo o de filtro.
final _statsHabitsProvider = Provider<AsyncValue<Map<int, StatsHabit>>>((ref) {
  final habits = ref.watch(_allHabitsProvider);
  final logs = ref.watch(habitLogsProvider);
  final index = ref.watch(habitLogsIndexProvider);
  for (final v in [habits, logs]) {
    if (v.hasError) return AsyncError(v.error!, v.stackTrace!);
  }
  final h = habits.value;
  final l = logs.value;
  final values = index.value;
  if (h == null || l == null || values == null) return const AsyncLoading();

  final times = <int, Map<String, DateTime>>{};
  for (final log in l) {
    final at = log.completedAt;
    if (at != null) (times[log.habitId] ??= {})[log.day] = at;
  }
  final today = ref.watch(todayProvider);
  return AsyncData({
    for (final habit in h)
      habit.id: StatsHabit(
        statsForHabit(habit, values[habit.id], today),
        archivedOn: archivedDay(
          archived: habit.archived,
          archivedAt: habit.archivedAt,
          createdAt: habit.createdAt,
          logs: values[habit.id] ?? const {},
        ),
        completedAt: times[habit.id] ?? const {},
      ),
  });
});

/// Lo que pinta la pestaña. Queda en caché: solo se recalcula si cambian los
/// datos, el periodo, el filtro o el día.
final statsReportProvider = Provider<AsyncValue<StatsReport>>((ref) {
  final period = ref.watch(statsSelectionProvider.select((s) => s.period));
  final habitId = ref.watch(statsHabitProvider.select((h) => h?.id));
  final today = ref.watch(todayProvider);
  return ref
      .watch(_statsHabitsProvider)
      .whenData(
        (habits) => StatsReport.of(
          habitId == null ? habits.values.toList() : [?habits[habitId]],
          period.rangeAt(today),
          today,
          single: habitId != null,
        ),
      );
});
