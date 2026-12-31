import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/database/app_database.dart';
import '../../../../core/database/database_providers.dart';
import '../../domain/habit_stats.dart';
import 'habits_controller.dart';

/// Rango que cubre toda la historia (las claves "yyyy-MM-dd" se comparan
/// como texto).
const _firstDayKey = '0000-01-01';
const _lastDayKey = '9999-12-31';

/// Agrupa los logs en memoria: habitId -> ("yyyy-MM-dd" -> valor).
Map<int, DayValues> groupLogsByHabit(List<HabitLog> logs) {
  final map = <int, DayValues>{};
  for (final log in logs) {
    (map[log.habitId] ??= {})[log.day] = log.value;
  }
  return map;
}

/// Todos los logs, con UNA sola consulta por rango.
///
/// Se pide toda la historia y no solo el año porque las rachas pueden cruzar
/// el 1 de enero y "mejor racha" es de siempre. Son pocas filas (una por
/// hábito por día) y de aquí salen rachas, heatmaps y las estadísticas de
/// cualquier periodo sin volver a consultar.
final habitLogsProvider = StreamProvider<List<HabitLog>>(
  (ref) =>
      ref.watch(habitsDaoProvider).watchLogsBetween(_firstDayKey, _lastDayKey),
);

/// Los mismos logs, agrupados por hábito.
final habitLogsIndexProvider = Provider<AsyncValue<Map<int, DayValues>>>(
  (ref) => ref.watch(habitLogsProvider).whenData(groupLogsByHabit),
);

HabitStats statsForHabit(Habit h, DayValues? logs, DateTime today) =>
    HabitStats(
      type: h.type,
      period: h.period,
      target: h.target,
      createdAt: h.createdAt,
      logs: logs ?? const {},
      today: today,
    );

/// Estadísticas por hábito activo (mapa vacío mientras carga).
final habitStatsMapProvider = Provider<Map<int, HabitStats>>((ref) {
  final habits = ref.watch(activeHabitsProvider).value;
  final index = ref.watch(habitLogsIndexProvider).value;
  if (habits == null || index == null) return const {};
  final today = ref.watch(todayProvider);
  return {for (final h in habits) h.id: statsForHabit(h, index[h.id], today)};
});

/// Rachas por hábito activo. Mientras carga devuelve un mapa vacío (las
/// cards simplemente no muestran la racha todavía).
final habitStreaksProvider = Provider<Map<int, HabitStreaks>>(
  (ref) => {
    for (final e in ref.watch(habitStatsMapProvider).entries)
      e.key: e.value.streaks,
  },
);

/// Lo que se pinta de un hábito en un año.
class HabitYearSummary {
  final Habit habit;
  final int year;

  /// 0.0 – 1.0, o null si en ese año aún no transcurre ningún periodo.
  final double? completion;

  /// Nivel 0–4 por día con progreso ("yyyy-MM-dd" -> nivel).
  final Map<String, int> levels;

  final HabitStreaks streaks;

  const HabitYearSummary({
    required this.habit,
    required this.year,
    required this.completion,
    required this.levels,
    required this.streaks,
  });

  factory HabitYearSummary.of(
    Habit habit,
    DayValues? logs,
    int year,
    DateTime today,
  ) {
    final stats = statsForHabit(habit, logs, today);
    return HabitYearSummary(
      habit: habit,
      year: year,
      completion: stats.yearCompletion(year),
      levels: stats.levelsForYear(year),
      streaks: stats.streaks,
    );
  }
}

/// Resumen de [year] de todos los hábitos activos.
final habitYearSummariesProvider =
    Provider.family<AsyncValue<List<HabitYearSummary>>, int>((ref, year) {
      final habits = ref.watch(activeHabitsProvider);
      final index = ref.watch(habitLogsIndexProvider);
      for (final v in [habits, index]) {
        if (v.hasError) return AsyncError(v.error!, v.stackTrace!);
      }
      final h = habits.value;
      final i = index.value;
      if (h == null || i == null) return const AsyncLoading();

      final today = ref.watch(todayProvider);
      return AsyncData([
        for (final habit in h)
          HabitYearSummary.of(habit, i[habit.id], year, today),
      ]);
    });

/// Resumen del año actual de UN hábito (pantalla de detalle).
/// null mientras carga o si el hábito ya no está activo.
final habitDetailSummaryProvider = Provider.family<HabitYearSummary?, int>((
  ref,
  habitId,
) {
  final habits = ref.watch(activeHabitsProvider).value;
  final index = ref.watch(habitLogsIndexProvider).value;
  if (habits == null || index == null) return null;
  final habit = habits.where((h) => h.id == habitId).firstOrNull;
  if (habit == null) return null;
  final today = ref.watch(todayProvider);
  return HabitYearSummary.of(habit, index[habitId], today.year, today);
});

/// Años que ofrece el selector: desde el primer hábito o log hasta hoy.
final habitStatsYearsProvider = Provider<List<int>>((ref) {
  final current = ref.watch(todayProvider).year;
  var first = current;
  for (final h in ref.watch(activeHabitsProvider).value ?? const <Habit>[]) {
    if (h.createdAt.year < first) first = h.createdAt.year;
  }
  final index = ref.watch(habitLogsIndexProvider).value ?? const {};
  for (final logs in index.values) {
    for (final key in logs.keys) {
      final y = int.tryParse(key.substring(0, 4));
      if (y != null && y < first) first = y;
    }
  }
  return [for (var y = first; y <= current; y++) y];
});
