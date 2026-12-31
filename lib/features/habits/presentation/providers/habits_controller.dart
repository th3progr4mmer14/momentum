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

HabitProgress progressFor(Habit h, Map<int, int> today, Map<int, int> week) {
  return HabitProgress.of(
    type: h.type,
    period: h.period,
    target: h.target,
    todayValue: today[h.id] ?? 0,
    weekValue: week[h.id] ?? 0,
  );
}

/// Día que se está viendo (y registrando) en la lista. Arranca en hoy y
/// vuelve a hoy cuando cambia el día. Nunca puede ser un día futuro.
class SelectedDayController extends Notifier<DateTime> {
  @override
  DateTime build() => ref.watch(todayProvider);

  void select(DateTime day) {
    final d = DateTime(day.year, day.month, day.day);
    if (d.isAfter(ref.read(todayProvider))) return;
    state = d;
  }
}

final selectedDayProvider = NotifierProvider<SelectedDayController, DateTime>(
  SelectedDayController.new,
);

/// Acciones sobre hábitos y su progreso del día [_day] (el seleccionado).
/// Registrar en un día futuro no hace nada.
class HabitsController {
  final HabitsDao _dao;
  final DateTime _day;
  final DateTime _today;

  HabitsController(this._dao, {required this._day, required this._today});

  String get _key => dayKey(_day);

  bool get canLog => !_day.isAfter(_today);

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
    HabitMoment timeOfDay = HabitMoment.anyTime,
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
        timeOfDay: Value(timeOfDay),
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

  /// Check: marca (1) o desmarca (0) el día.
  Future<void> setDone(int habitId, bool done) =>
      setValue(habitId, done ? 1 : 0);

  /// Count / duration: suma (o resta) al día.
  Future<void> add(int habitId, int delta) async {
    if (!canLog) return;
    await _dao.addProgress(habitId, _key, delta);
  }

  /// Valor exacto del día (bottom sheet).
  Future<void> setValue(int habitId, int value) async {
    if (!canLog) return;
    await _dao.setValue(habitId, _key, value < 0 ? 0 : value);
  }
}

final habitsControllerProvider = Provider<HabitsController>(
  (ref) => HabitsController(
    ref.watch(habitsDaoProvider),
    day: ref.watch(selectedDayProvider),
    today: ref.watch(todayProvider),
  ),
);
