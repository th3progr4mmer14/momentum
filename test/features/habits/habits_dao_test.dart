import 'package:drift/drift.dart' hide isNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:momentum/core/database/app_database.dart';
import 'package:momentum/features/habits/data/habits_dao.dart';
import 'package:momentum/features/habits/data/tables.dart';
import 'package:momentum/shared/utils/day_key.dart';

void main() {
  late AppDatabase db;
  late HabitsDao dao;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    dao = db.habitsDao;
  });

  tearDown(() => db.close());

  Future<int> newHabit({String name = 'Agua', int sortOrder = 0}) {
    return dao.createHabit(
      HabitsCompanion.insert(
        name: name,
        color: 0xFF90CAF9,
        icon: 'water',
        type: HabitType.count,
        period: HabitPeriod.daily,
        target: const Value(8),
        sortOrder: Value(sortOrder),
      ),
    );
  }

  Future<List<HabitLog>> logsOf(int habitId) =>
      dao.watchLogsForHabit(habitId, '0000-01-01', '9999-12-31').first;

  group('HabitsDao', () {
    test('addProgress acumula en el mismo día (1+1+1 = 3)', () async {
      final id = await newHabit();
      await dao.addProgress(id, '2026-12-19', 1);
      await dao.addProgress(id, '2026-12-19', 1);
      await dao.addProgress(id, '2026-12-19', 1);

      final logs = await logsOf(id);
      expect(logs, hasLength(1));
      expect(logs.single.value, 3);
    });

    test('addProgress con delta negativo no baja de 0', () async {
      final id = await newHabit();
      await dao.addProgress(id, '2026-12-19', 2);
      await dao.addProgress(id, '2026-12-19', -5);
      expect((await logsOf(id)).single.value, 0);

      // Primer registro del día ya negativo: también queda en 0.
      await dao.addProgress(id, '2026-12-20', -1);
      final logs = await logsOf(id);
      expect(logs.firstWhere((l) => l.day == '2026-12-20').value, 0);
    });

    test('setValue sobrescribe el valor', () async {
      final id = await newHabit();
      await dao.addProgress(id, '2026-12-19', 4);
      await dao.setValue(id, '2026-12-19', 1);
      expect((await logsOf(id)).single.value, 1);

      await dao.setValue(id, '2026-12-19', 0);
      expect((await logsOf(id)).single.value, 0);
    });

    test('días distintos generan filas distintas', () async {
      final id = await newHabit();
      await dao.addProgress(id, '2026-12-18', 1);
      await dao.addProgress(id, '2026-12-19', 2);
      await dao.addProgress(id, '2026-12-20', 3);

      final logs = await logsOf(id);
      expect(logs.map((l) => l.day), [
        '2026-12-18',
        '2026-12-19',
        '2026-12-20',
      ]);
      expect(logs.map((l) => l.value), [1, 2, 3]);

      final between = await dao
          .watchLogsBetween('2026-12-19', '2026-12-20')
          .first;
      expect(between.map((l) => l.day), ['2026-12-19', '2026-12-20']);
    });

    test('borrar un hábito borra sus logs (cascade)', () async {
      final id = await newHabit();
      final other = await newHabit(name: 'Leer');
      await dao.addProgress(id, '2026-12-19', 1);
      await dao.addProgress(id, '2026-12-20', 1);
      await dao.addProgress(other, '2026-12-19', 1);

      await dao.deleteHabit(id);

      final all = await dao.watchLogsBetween('0000-01-01', '9999-12-31').first;
      expect(all, hasLength(1));
      expect(all.single.habitId, other);
    });

    test('watchActiveHabits no regresa archivados', () async {
      final a = await newHabit(name: 'Agua', sortOrder: 2);
      final b = await newHabit(name: 'Leer', sortOrder: 1);
      final c = await newHabit(name: 'Correr', sortOrder: 0);
      await dao.archiveHabit(c);

      final active = await dao.watchActiveHabits().first;
      expect(active.map((h) => h.id), [b, a]);
      expect(active.every((h) => !h.archived), isTrue);
    });
  });

  group('dayKey / parseDayKey', () {
    test('formatea con padding', () {
      expect(dayKey(DateTime(2026, 1, 5)), '2026-01-05');
      expect(dayKey(DateTime(2026, 12, 19, 23, 59)), '2026-12-19');
    });

    test('ida y vuelta', () {
      final d = parseDayKey('2026-03-07');
      expect(d, DateTime(2026, 3, 7));
      expect(d.isUtc, isFalse);
      expect(d.hour, 0);
      expect(dayKey(d), '2026-03-07');

      for (final key in ['2024-02-29', '2026-12-31', '2027-01-01']) {
        expect(dayKey(parseDayKey(key)), key);
      }
    });
  });
}
