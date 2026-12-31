import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../../core/database/app_database.dart';
import '../../../../core/providers/providers.dart';
import '../../data/tables.dart';
import '../../domain/day_completion.dart';
import '../../domain/habit_progress.dart';
import 'habit_stats_providers.dart';
import 'habits_controller.dart';

/// Un hábito con su progreso en el día seleccionado.
class HabitWithProgress {
  final Habit habit;
  final HabitProgress progress;

  /// Avance 0–1 de los últimos 5 días, terminando en el seleccionado.
  final List<double> recent;

  const HabitWithProgress(this.habit, this.progress, this.recent);
}

/// Lista de la pantalla principal para el día seleccionado. Sale del índice
/// de logs en memoria: cambiar de día no consulta la BD ni parpadea.
final habitsWithProgressProvider =
    Provider<AsyncValue<List<HabitWithProgress>>>((ref) {
      final habits = ref.watch(activeHabitsProvider);
      final index = ref.watch(habitLogsIndexProvider);
      for (final v in [habits, index]) {
        if (v.hasError) return AsyncError(v.error!, v.stackTrace!);
      }
      final list = habits.value;
      if (list == null || index.value == null) return const AsyncLoading();

      final day = ref.watch(selectedDayProvider);
      final stats = ref.watch(habitStatsMapProvider);
      final monday = weekStart(day);
      return AsyncData([
        for (final h in list)
          if (stats[h.id] case final s?)
            HabitWithProgress(
              h,
              HabitProgress.of(
                type: h.type,
                period: h.period,
                target: h.target,
                todayValue: s.valueOn(day),
                weekValue: [
                  for (var i = 0; i < 7; i++)
                    s.valueOn(
                      DateTime(monday.year, monday.month, monday.day + i),
                    ),
                ].fold(0, (a, b) => a + b),
              ),
              recentDays(s, day),
            ),
      ]);
    });

/// % de hábitos cumplidos de un día (anillos de la tira de la semana).
final dayCompletionProvider = Provider.family<DayCompletion, DateTime>(
  (ref, day) => dayCompletion(ref.watch(habitStatsMapProvider).values, day),
);

/// Días seguidos con todos los hábitos diarios cumplidos.
final globalStreakProvider = Provider<int>(
  (ref) => globalStreak(
    ref.watch(habitStatsMapProvider).values,
    ref.watch(todayProvider),
  ),
);

/// Primer día al que se puede llegar deslizando la tira: siempre hay al
/// menos 4 semanas hacia atrás.
final firstStripDayProvider = Provider<DateTime>((ref) {
  final today = ref.watch(todayProvider);
  final first = firstTrackedDay(ref.watch(habitStatsMapProvider).values, today);
  final min = DateTime(today.year, today.month, today.day - 28);
  return first.isBefore(min) ? first : min;
});

/// Secciones colapsadas de la lista (se recuerdan entre sesiones).
class CollapsedMomentsController extends Notifier<Set<HabitMoment>> {
  static const _key = 'habits_collapsed_moments';

  SharedPreferences get _prefs => ref.read(sharedPreferencesProvider);

  @override
  Set<HabitMoment> build() {
    final names = _prefs.getStringList(_key) ?? const [];
    return {
      for (final m in HabitMoment.values)
        if (names.contains(m.name)) m,
    };
  }

  Future<void> toggle(HabitMoment moment) async {
    state = state.contains(moment)
        ? ({...state}..remove(moment))
        : {...state, moment};
    await _prefs.setStringList(_key, [for (final m in state) m.name]);
  }
}

final collapsedMomentsProvider =
    NotifierProvider<CollapsedMomentsController, Set<HabitMoment>>(
      CollapsedMomentsController.new,
    );
