import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';

import '../../features/habits/data/habits_dao.dart';
import '../../features/habits/data/tables.dart';

part 'app_database.g.dart';

@DriftDatabase(tables: [Habits, HabitLogs], daos: [HabitsDao])
class AppDatabase extends _$AppDatabase {
  /// En tests se le pasa `NativeDatabase.memory()`.
  AppDatabase([QueryExecutor? e])
    : super(e ?? driftDatabase(name: 'momentum_db'));

  @override
  int get schemaVersion => 1;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    beforeOpen: (details) async {
      // SQLite trae las FK apagadas por defecto; sin esto no hay cascade.
      await customStatement('PRAGMA foreign_keys = ON');
    },
  );
}
