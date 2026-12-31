import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:momentum/core/database/app_database.dart';
import 'package:momentum/core/database/database_providers.dart';
import 'package:momentum/features/habits/data/tables.dart';
import 'package:momentum/features/habits/domain/day_completion.dart';
import 'package:momentum/features/habits/domain/habit_stats.dart';
import 'package:momentum/features/habits/presentation/providers/habits_controller.dart';

void main() {
  final today = DateTime(2026, 12, 19); // sábado
  DateTime dec(int d) => DateTime(2026, 12, d);

  /// Hábito con [values]: día de diciembre -> valor.
  HabitStats stats(
    Map<int, int> values, {
    HabitType type = HabitType.check,
    HabitPeriod period = HabitPeriod.daily,
    int target = 1,
    int createdOn = 1,
  }) => HabitStats(
    type: type,
    period: period,
    target: target,
    createdAt: dec(createdOn),
    logs: {
      for (final e in values.entries)
        '2026-12-${e.key.toString().padLeft(2, '0')}': e.value,
    },
    today: today,
  );

  group('% del día', () {
    test('cuenta los cumplidos; el progreso parcial no cuenta', () {
      final all = [
        stats({19: 1}),
        stats({19: 3}, type: HabitType.count, target: 8),
        stats({19: 8}, type: HabitType.count, target: 8),
        stats({}),
      ];
      final c = dayCompletion(all, today);
      expect(c, const DayCompletion(done: 2, total: 4));
      expect(c.fraction, 0.5);
      expect(c.isPerfect, isFalse);
    });

    test('un hábito no cuenta antes de crearse, salvo que lo registres', () {
      final all = [
        stats({10: 1}),
        stats({12: 1}, createdOn: 15),
      ];
      expect(dayCompletion(all, dec(10)).isPerfect, isTrue);
      expect(
        dayCompletion(all, dec(12)),
        const DayCompletion(done: 1, total: 2),
      );
      expect(dayCompletion(all, dec(15)).total, 2);
    });

    test('los semanales no cuentan', () {
      final weekly = stats({}, period: HabitPeriod.weekly, target: 3);
      expect(dayCompletion([weekly], today), DayCompletion.empty);
      expect(dayCompletion([weekly], today).isPerfect, isFalse);
      expect(dayCompletion([], today).fraction, 0);
    });
  });

  group('racha global', () {
    Map<int, int> done(int from, int to) => {
      for (var d = from; d <= to; d++) d: 1,
    };

    test('días seguidos con TODOS cumplidos', () {
      expect(
        globalStreak([stats(done(10, 19)), stats(done(16, 19))], today),
        4,
      );
    });

    test('hoy pendiente no la rompe; ayer incompleto sí', () {
      expect(
        globalStreak([stats(done(10, 19)), stats(done(16, 18))], today),
        3,
      );
      expect(
        globalStreak([stats(done(10, 18)), stats(done(10, 17))], today),
        0,
      );
    });

    test('un hábito nuevo no borra la racha anterior', () {
      final all = [
        stats(done(10, 19)),
        stats({19: 1}, createdOn: 19),
      ];
      expect(globalStreak(all, today), 10);
    });

    test('sin hábitos, o solo semanales, es 0', () {
      expect(globalStreak([], today), 0);
      expect(
        globalStreak([stats(done(1, 19), period: HabitPeriod.weekly)], today),
        0,
      );
    });
  });

  test('últimos 5 días, del más viejo al más nuevo', () {
    final s = stats({15: 8, 17: 4, 19: 20}, type: HabitType.count, target: 8);
    expect(recentDays(s, today), [1, 0, 0.5, 0, 1]);
  });

  group('registro por día', () {
    late AppDatabase db;
    late ProviderContainer container;
    late int id;

    setUp(() async {
      db = AppDatabase(NativeDatabase.memory());
      container = ProviderContainer(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          todayProvider.overrideWithValue(today),
        ],
      );
      id = await db.habitsDao.createHabit(
        HabitsCompanion.insert(
          name: 'Agua',
          color: 1,
          icon: 'water',
          type: HabitType.count,
          period: HabitPeriod.daily,
        ),
      );
    });
    tearDown(() async {
      container.dispose();
      await db.close();
    });

    test('todo el registro usa el día seleccionado', () async {
      container.read(selectedDayProvider.notifier).select(dec(17));
      final ctrl = container.read(habitsControllerProvider);
      await ctrl.add(id, 2);
      await ctrl.add(id, 1);
      final log = await db.select(db.habitLogs).getSingle();
      expect((log.day, log.value), ('2026-12-17', 3));

      await ctrl.setValue(id, 7);
      expect((await db.select(db.habitLogs).getSingle()).value, 7);
      await ctrl.setDone(id, false);
      expect((await db.select(db.habitLogs).getSingle()).value, 0);
    });

    test('un día futuro no se selecciona ni se registra', () async {
      container.read(selectedDayProvider.notifier).select(dec(20));
      expect(container.read(selectedDayProvider), today);

      final ctrl = HabitsController(db.habitsDao, day: dec(20), today: today);
      expect(ctrl.canLog, isFalse);
      await ctrl.add(id, 1);
      await ctrl.setDone(id, true);
      await ctrl.setValue(id, 5);
      expect(await db.select(db.habitLogs).get(), isEmpty);
    });
  });
}
