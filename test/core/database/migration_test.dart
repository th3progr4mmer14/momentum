import 'package:drift_dev/api/migrations_native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:momentum/core/database/app_database.dart';
import 'package:momentum/features/habits/data/tables.dart';

import '../../generated_migrations/schema.dart';

/// Los esquemas de cada versión viven en drift_schemas/ y los helpers en
/// test/generated_migrations/. Al subir schemaVersion:
///   dart run drift_dev schema dump lib/core/database/app_database.dart drift_schemas/drift_schema_vN.json
///   dart run drift_dev schema generate drift_schemas/ test/generated_migrations/
void main() {
  late SchemaVerifier verifier;

  setUpAll(() => verifier = SchemaVerifier(GeneratedHelper()));

  for (final from in [1, 2, 3, 4, 5]) {
    test(
      'v$from -> v6: el esquema migrado es igual al de una BD nueva',
      () async {
        final connection = await verifier.startAt(from);
        final db = AppDatabase(connection);
        await verifier.migrateAndValidate(db, 6);
        await db.close();
      },
    );
  }

  test('v2 -> v6: conserva los recordatorios, sin mensaje propio', () async {
    final schema = await verifier.schemaAt(2);
    schema.rawDatabase.execute(
      "INSERT INTO habits (id, name, color, icon, type, target, unit, period, "
      "sort_order, archived, created_at, reminder_enabled, reminder_times) "
      "VALUES (1, 'Agua', 1, 'water', 'count', 8, 'vasos', 'daily', 0, 0, "
      "1767225600, 1, '[\"08:00\"]')",
    );
    schema.rawDatabase.execute(
      "INSERT INTO habit_logs (id, habit_id, day, value) VALUES "
      "(1, 1, '2026-12-19', 5)",
    );

    final db = AppDatabase(schema.newConnection());
    await verifier.migrateAndValidate(db, 6);

    final habit = await db.select(db.habits).getSingle();
    expect(habit.name, 'Agua');
    expect(habit.reminderEnabled, isTrue);
    expect(habit.reminderTimes, '["08:00"]');
    expect(habit.reminderMessage, isNull);
    expect((await db.select(db.habitLogs).getSingle()).value, 5);
    await db.close();
  });

  test('v1 -> v6: los hábitos existentes quedan sin recordatorios', () async {
    final schema = await verifier.schemaAt(1);
    // Datos tal como los dejaba la v1 (created_at en segundos Unix).
    schema.rawDatabase.execute(
      "INSERT INTO habits (id, name, color, icon, type, target, unit, period, "
      "sort_order, archived, created_at) VALUES "
      "(1, 'Agua', 1, 'water', 'count', 8, 'vasos', 'daily', 0, 0, 1767225600), "
      "(2, 'Gym', 2, 'gym', 'check', 3, NULL, 'weekly', 1, 1, 1767225600)",
    );
    schema.rawDatabase.execute(
      "INSERT INTO habit_logs (id, habit_id, day, value) VALUES "
      "(1, 1, '2026-12-19', 5)",
    );

    final db = AppDatabase(schema.newConnection());
    await verifier.migrateAndValidate(db, 6);

    final habits = await db.select(db.habits).get();
    expect(habits.map((h) => h.name), ['Agua', 'Gym']);
    expect(habits.map((h) => h.reminderEnabled), [false, false]);
    expect(habits.map((h) => h.reminderTimes), ['[]', '[]']);
    expect(habits.map((h) => h.reminderMessage), [null, null]);
    expect(habits.map((h) => h.timeOfDay).toSet(), {HabitMoment.anyTime});
    // Lo demás sigue intacto.
    expect(habits.first.type, HabitType.count);
    expect(habits.first.unit, 'vasos');
    expect(habits.last.archived, isTrue);
    expect((await db.select(db.habitLogs).getSingle()).value, 5);
    await db.close();
  });

  test('v3 -> v6: "cualquier hora" por defecto, lo demás igual', () async {
    final schema = await verifier.schemaAt(3);
    schema.rawDatabase.execute(
      "INSERT INTO habits (id, name, color, icon, type, target, unit, period, "
      "sort_order, archived, created_at, reminder_enabled, reminder_times, "
      "reminder_message) VALUES (1, 'Agua', 1, 'water', 'count', 8, 'vasos', "
      "'daily', 0, 0, 1767225600, 1, '[\"08:00\"]', 'Agua, papu')",
    );
    schema.rawDatabase.execute(
      "INSERT INTO habit_logs (id, habit_id, day, value) VALUES "
      "(1, 1, '2026-12-19', 5)",
    );

    final db = AppDatabase(schema.newConnection());
    await verifier.migrateAndValidate(db, 6);

    final habit = await db.select(db.habits).getSingle();
    expect(habit.timeOfDay, HabitMoment.anyTime);
    expect(habit.reminderMessage, 'Agua, papu');
    expect(habit.reminderTimes, '["08:00"]');
    expect((await db.select(db.habitLogs).getSingle()).value, 5);
    await db.close();
  });

  test('v4 -> v6: registros sin hora, archivados sin fecha', () async {
    final schema = await verifier.schemaAt(4);
    schema.rawDatabase.execute(
      "INSERT INTO habits (id, name, color, icon, type, target, unit, period, "
      "sort_order, archived, created_at, time_of_day) VALUES "
      "(1, 'Agua', 1, 'water', 'count', 8, 'vasos', 'daily', 0, 0, "
      "1767225600, 'morning'), "
      "(2, 'Gym', 2, 'gym', 'check', 3, NULL, 'weekly', 1, 1, 1767225600, "
      "'anyTime')",
    );
    schema.rawDatabase.execute(
      "INSERT INTO habit_logs (id, habit_id, day, value) VALUES "
      "(1, 1, '2026-12-19', 8), (2, 2, '2026-12-19', 1)",
    );

    final db = AppDatabase(schema.newConnection());
    await verifier.migrateAndValidate(db, 6);

    final habits = await db.select(db.habits).get();
    expect(habits.map((h) => h.timeOfDay), [
      HabitMoment.morning,
      HabitMoment.anyTime,
    ]);
    expect(habits.map((h) => h.archived), [false, true]);
    expect(habits.map((h) => h.archivedAt), [null, null]);
    final logs = await db.select(db.habitLogs).get();
    expect(logs.map((l) => l.value), [8, 1]);
    expect(logs.map((l) => l.completedAt), [null, null]);
    await db.close();
  });

  test('v5 -> v6: datos intactos, sin retos ni medallas', () async {
    final schema = await verifier.schemaAt(5);
    schema.rawDatabase.execute(
      "INSERT INTO habits (id, name, color, icon, type, target, unit, period, "
      "sort_order, archived, created_at, time_of_day) VALUES "
      "(1, 'Agua', 1, 'water', 'count', 8, 'vasos', 'daily', 0, 0, "
      "1767225600, 'morning')",
    );
    schema.rawDatabase.execute(
      "INSERT INTO habit_logs (id, habit_id, day, value, completed_at) VALUES "
      "(1, 1, '2026-12-19', 8, 1766170800)",
    );

    final db = AppDatabase(schema.newConnection());
    await verifier.migrateAndValidate(db, 6);

    expect((await db.select(db.habits).getSingle()).name, 'Agua');
    final log = await db.select(db.habitLogs).getSingle();
    expect(log.value, 8);
    expect(log.completedAt, isNotNull);
    expect(await db.select(db.challenges).get(), isEmpty);
    expect(await db.select(db.achievements).get(), isEmpty);

    // Las tablas nuevas funcionan, con su cascade.
    await db.challengesDao.start(
      habitId: 1,
      length: 7,
      period: HabitPeriod.daily,
      startDate: DateTime(2026, 12, 19),
    );
    await db.habitsDao.deleteHabit(1);
    expect(await db.select(db.challenges).get(), isEmpty);
    await db.close();
  });
}
