import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';

import '../../features/challenges/data/challenges_dao.dart';
import '../../features/challenges/data/tables.dart';
import '../../features/habits/data/habits_dao.dart';
import '../../features/habits/data/tables.dart';

part 'app_database.g.dart';

@DriftDatabase(
  tables: [Habits, HabitLogs, Challenges, Achievements],
  daos: [HabitsDao, ChallengesDao],
)
class AppDatabase extends _$AppDatabase {
  /// En tests se le pasa `NativeDatabase.memory()`.
  AppDatabase([QueryExecutor? e])
    : super(e ?? driftDatabase(name: 'momentum_db'));

  @override
  int get schemaVersion => 6;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (m) => m.createAll(),
    onUpgrade: (m, from, to) async {
      // v1 -> v2: recordatorios. Los hábitos existentes quedan apagados
      // y sin horas (los defaults de las columnas).
      if (from < 2) {
        await m.addColumn(habits, habits.reminderEnabled);
        await m.addColumn(habits, habits.reminderTimes);
      }
      // v2 -> v3: mensaje propio del recordatorio (null = genérico).
      if (from < 3) {
        await m.addColumn(habits, habits.reminderMessage);
      }
      // v3 -> v4: momento del día (los existentes: "cualquier hora").
      if (from < 4) {
        await m.addColumn(habits, habits.timeOfDay);
      }
      // v4 -> v5: hora en que se cumplió la meta y fecha de archivado
      // (null en lo que ya existía).
      if (from < 5) {
        await m.addColumn(habitLogs, habitLogs.completedAt);
        await m.addColumn(habits, habits.archivedAt);
      }
      // v5 -> v6: retos y medallas.
      if (from < 6) {
        await m.createTable(challenges);
        await m.createTable(achievements);
      }
    },
    beforeOpen: (details) async {
      // SQLite trae las FK apagadas por defecto; sin esto no hay cascade.
      await customStatement('PRAGMA foreign_keys = ON');
    },
  );
}
