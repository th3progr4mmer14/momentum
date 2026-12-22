import 'dart:async';

import 'package:drift/drift.dart' show Value;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/database/app_database.dart';
import '../../../../core/database/database_providers.dart';
import '../../../../shared/utils/day_key.dart';
import '../../data/habits_dao.dart';
import '../../data/tables.dart';
import '../../domain/habit_progress.dart';
import '../../domain/reminder_times.dart';

final todayProvider = Provider<DateTime>((ref) {
  final now = DateTime.now();
  final tomorrow = DateTime(now.year, now.month, now.day + 1);
  final timer = Timer(
    tomorrow.difference(now) + const Duration(seconds: 1),
    ref.invalidateSelf,
  );
  ref.onDispose(timer.cancel);
  return DateTime(now.year, now.month, now.day);
});

final activeHabitsProvider = StreamProvider<List<Habit>>(
  (ref) => ref.watch(habitsDaoProvider).watchActiveHabits(),
);

Map<int, int> _sumByHabit(List<HabitLog> logs) {
  final map = <int, int>{};
  for (final log in logs) {
    map[log.habitId] = (map[log.habitId] ?? 0) + log.value;
  }
  return map;
}

final todayValuesProvider = StreamProvider<Map<int, int>>((ref) {
  final today = dayKey(ref.watch(todayProvider));
  return ref
      .watch(habitsDaoProvider)
      .watchLogsBetween(today, today)
      .map(_sumByHabit);
});

final weekValuesProvider = StreamProvider<Map<int, int>>((ref) {
  final today = ref.watch(todayProvider);
  return ref
      .watch(habitsDaoProvider)
      .watchLogsBetween(dayKey(weekStart(today)), dayKey(weekEnd(today)))
      .map(_sumByHabit);
});

/// Un hábito con su progreso del periodo.
class HabitWithProgress {
  final Habit habit;
  final HabitProgress progress;
  const HabitWithProgress(this.habit, this.progress);
}

HabitProgress progressFor(Habit h, Map<int, int> today, Map<int, int> week) {
  return HabitProgress.of(
    type: h.type,
    period: h.period,
    target: h.target,
    todayValue: today[h.id] ?? 0,
    weekValue: week[h.id] ?? 0,
  );
}

/// Lista de la pantalla principal: combina los tres streams. Se arma a mano
/// (en vez de un FutureProvider con await) para no parpadear en "cargando"
/// cada vez que cambia un log.
final habitsWithProgressProvider =
    Provider<AsyncValue<List<HabitWithProgress>>>((ref) {
      final habits = ref.watch(activeHabitsProvider);
      final today = ref.watch(todayValuesProvider);
      final week = ref.watch(weekValuesProvider);

      for (final v in [habits, today, week]) {
        if (v.hasError) return AsyncError(v.error!, v.stackTrace!);
      }
      final h = habits.value;
      final t = today.value;
      final w = week.value;
      if (h == null || t == null || w == null) return const AsyncLoading();

      return AsyncData([
        for (final habit in h)
          HabitWithProgress(habit, progressFor(habit, t, w)),
      ]);
    });

/// Acciones sobre hábitos y su progreso del día.
class HabitsController {
  final HabitsDao _dao;
  final DateTime _today;

  HabitsController(this._dao, this._today);

  String get _todayKey => dayKey(_today);

  Future<int> create({
    required String name,
    required int color,
    required String icon,
    required HabitType type,
    required int target,
    required String? unit,
    required HabitPeriod period,
    required int sortOrder,
    bool reminderEnabled = false,
    List<ReminderTime> reminderTimes = const [],
    String? reminderMessage,
  }) {
    return _dao.createHabit(
      HabitsCompanion.insert(
        name: name,
        color: color,
        icon: icon,
        type: type,
        period: period,
        target: Value(effectiveTarget(type, period, target)),
        unit: Value(unit),
        sortOrder: Value(sortOrder),
        reminderEnabled: Value(reminderEnabled && reminderTimes.isNotEmpty),
        reminderTimes: Value(encodeReminderTimes(reminderTimes)),
        reminderMessage: Value(normalizeReminderMessage(reminderMessage)),
      ),
    );
  }

  Future<void> update(Habit habit) => _dao.updateHabit(
    habit.copyWith(
      target: effectiveTarget(habit.type, habit.period, habit.target),
    ),
  );

  Future<void> archive(int id) => _dao.archiveHabit(id);

  Future<void> delete(int id) => _dao.deleteHabit(id);

  /// Check: marca (1) o desmarca (0) el día de hoy.
  Future<void> setDone(int habitId, bool done) =>
      _dao.setValue(habitId, _todayKey, done ? 1 : 0);

  /// Count / duration: suma (o resta) al día de hoy.
  Future<void> add(int habitId, int delta) =>
      _dao.addProgress(habitId, _todayKey, delta);

  /// Valor exacto de hoy (bottom sheet).
  Future<void> setToday(int habitId, int value) =>
      _dao.setValue(habitId, _todayKey, value < 0 ? 0 : value);
}

final habitsControllerProvider = Provider<HabitsController>(
  (ref) =>
      HabitsController(ref.watch(habitsDaoProvider), ref.watch(todayProvider)),
);
