import 'dart:math';

import 'package:drift/drift.dart';

import '../../../core/database/app_database.dart';
import '../domain/habit_progress.dart';
import 'tables.dart';

part 'habits_dao.g.dart';

@DriftAccessor(tables: [Habits, HabitLogs])
class HabitsDao extends DatabaseAccessor<AppDatabase> with _$HabitsDaoMixin {
  HabitsDao(super.attachedDatabase);

  // ---------------------------------------------------------------- Hábitos

  /// Hábitos no archivados, en el orden que eligió el usuario.
  Stream<List<Habit>> watchActiveHabits() {
    return (select(habits)
          ..where((h) => h.archived.equals(false))
          ..orderBy([
            (h) => OrderingTerm.asc(h.sortOrder),
            (h) => OrderingTerm.asc(h.id),
          ]))
        .watch();
  }

  /// Todos, también los archivados (las estadísticas los cuentan hasta el día
  /// en que se archivaron).
  Stream<List<Habit>> watchAllHabits() =>
      (select(habits)..orderBy([(h) => OrderingTerm.asc(h.id)])).watch();

  Future<int> createHabit(HabitsCompanion habit) => into(habits).insert(habit);

  Future<bool> updateHabit(Habit habit) => update(habits).replace(habit);

  Future<int> archiveHabit(int id, {DateTime? now}) {
    return (update(habits)..where((h) => h.id.equals(id))).write(
      HabitsCompanion(
        archived: const Value(true),
        archivedAt: Value(now ?? DateTime.now()),
      ),
    );
  }

  /// Borra el hábito; sus logs se van por el `ON DELETE CASCADE`.
  Future<int> deleteHabit(int id) {
    return (delete(habits)..where((h) => h.id.equals(id))).go();
  }

  // ------------------------------------------------------------------- Logs

  /// Suma [delta] al progreso del día (crea la fila si no existe).
  /// El valor nunca queda por debajo de 0.
  Future<void> addProgress(
    int habitId,
    String day,
    int delta, {
    DateTime? now,
  }) => _upsert(habitId, day, (old) => max(0, old + delta), now);

  /// Pone el valor exacto del día (para hábitos tipo check: 0 / 1).
  Future<void> setValue(int habitId, String day, int value, {DateTime? now}) =>
      _upsert(habitId, day, (_) => value, now);

  /// Escribe el valor nuevo y mantiene `completedAt`: se pone al cruzar la
  /// meta del día, se conserva mientras siga cumplida y se borra al bajar.
  Future<void> _upsert(
    int habitId,
    String day,
    int Function(int old) next,
    DateTime? now,
  ) => transaction(() async {
    final habit = await (select(
      habits,
    )..where((h) => h.id.equals(habitId))).getSingleOrNull();
    final old =
        await (select(habitLogs)
              ..where((l) => l.habitId.equals(habitId) & l.day.equals(day)))
            .getSingleOrNull();
    final value = next(old?.value ?? 0);

    final goal = habit == null
        ? 1
        : dayGoal(habit.type, habit.period, habit.target);
    final DateTime? completedAt;
    if (value < goal) {
      completedAt = null;
    } else if (old != null && old.value >= goal) {
      completedAt = old.completedAt; // ya estaba cumplida
    } else {
      completedAt = now ?? DateTime.now();
    }

    await into(habitLogs).insert(
      HabitLogsCompanion.insert(
        habitId: habitId,
        day: day,
        value: Value(value),
        completedAt: Value(completedAt),
      ),
      onConflict: DoUpdate(
        (_) => HabitLogsCompanion(
          value: Value(value),
          completedAt: Value(completedAt),
        ),
        target: [habitLogs.habitId, habitLogs.day],
      ),
    );
  });

  /// Logs de todos los hábitos entre [from] y [to] (claves "yyyy-MM-dd",
  /// inclusivas). La comparación de texto funciona por el formato con padding.
  Stream<List<HabitLog>> watchLogsBetween(String from, String to) {
    return (select(habitLogs)
          ..where((l) => l.day.isBetweenValues(from, to))
          ..orderBy([(l) => OrderingTerm.asc(l.day)]))
        .watch();
  }

  Stream<List<HabitLog>> watchLogsForHabit(
    int habitId,
    String from,
    String to,
  ) {
    return (select(habitLogs)
          ..where(
            (l) => l.habitId.equals(habitId) & l.day.isBetweenValues(from, to),
          )
          ..orderBy([(l) => OrderingTerm.asc(l.day)]))
        .watch();
  }
}
