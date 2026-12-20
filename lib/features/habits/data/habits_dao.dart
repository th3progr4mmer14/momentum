import 'package:drift/drift.dart';

import '../../../core/database/app_database.dart';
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

  Future<int> createHabit(HabitsCompanion habit) => into(habits).insert(habit);

  Future<bool> updateHabit(Habit habit) => update(habits).replace(habit);

  Future<int> archiveHabit(int id) {
    return (update(habits)..where((h) => h.id.equals(id))).write(
      const HabitsCompanion(archived: Value(true)),
    );
  }

  /// Borra el hábito; sus logs se van por el `ON DELETE CASCADE`.
  Future<int> deleteHabit(int id) {
    return (delete(habits)..where((h) => h.id.equals(id))).go();
  }

  // ------------------------------------------------------------------- Logs

  /// Suma [delta] al progreso del día (crea la fila si no existe).
  /// El valor nunca queda por debajo de 0.
  Future<void> addProgress(int habitId, String day, int delta) {
    return into(habitLogs).insert(
      HabitLogsCompanion.insert(
        habitId: habitId,
        day: day,
        value: Value(delta < 0 ? 0 : delta),
      ),
      onConflict: DoUpdate((old) {
        final sum = old.value + Variable<int>(delta);
        return HabitLogsCompanion.custom(
          value: CaseWhenExpression<int>(
            cases: [
              CaseWhen(sum.isSmallerThanValue(0), then: const Constant(0)),
            ],
            orElse: sum,
          ),
        );
      }, target: [habitLogs.habitId, habitLogs.day]),
    );
  }

  /// Pone el valor exacto del día (para hábitos tipo check: 0 / 1).
  Future<void> setValue(int habitId, String day, int value) {
    return into(habitLogs).insert(
      HabitLogsCompanion.insert(
        habitId: habitId,
        day: day,
        value: Value(value),
      ),
      onConflict: DoUpdate(
        (old) => HabitLogsCompanion(value: Value(value)),
        target: [habitLogs.habitId, habitLogs.day],
      ),
    );
  }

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
