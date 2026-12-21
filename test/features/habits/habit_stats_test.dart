import 'package:flutter_test/flutter_test.dart';

import 'package:momentum/features/habits/data/tables.dart';
import 'package:momentum/features/habits/domain/habit_stats.dart';
import 'package:momentum/shared/utils/day_key.dart';

/// Hoy en los tests: sábado 19 de diciembre de 2026.
final today = DateTime(2026, 12, 19);

DateTime day(int y, int m, int d) => DateTime(y, m, d);

/// Logs con [value] en cada uno de [days].
DayValues logsOn(Iterable<DateTime> days, [int value = 1]) => {
  for (final d in days) dayKey(d): value,
};

/// Los [n] días que terminan en [end] (inclusive).
Iterable<DateTime> daysEndingAt(DateTime end, int n) =>
    List.generate(n, (i) => DateTime(end.year, end.month, end.day - i));

HabitStats stats({
  HabitType type = HabitType.check,
  HabitPeriod period = HabitPeriod.daily,
  int target = 1,
  DateTime? createdAt,
  DayValues logs = const {},
  DateTime? now,
}) => HabitStats(
  type: type,
  period: period,
  target: target,
  createdAt: createdAt ?? day(2026, 1, 1),
  logs: logs,
  today: now ?? today,
);

void main() {
  group('racha diaria', () {
    test('sin logs es 0', () {
      expect(stats().streaks, HabitStreaks.zero);
    });

    test('cuenta días consecutivos incluyendo hoy', () {
      final s = stats(logs: logsOn(daysEndingAt(today, 5)));
      expect(s.currentStreak, 5);
      expect(s.bestStreak, 5);
    });

    test('si hoy aún no se cumple, se cuenta desde ayer', () {
      final s = stats(logs: logsOn(daysEndingAt(day(2026, 12, 18), 3)));
      expect(s.currentStreak, 3);
    });

    test('si ayer tampoco se cumplió, la racha es 0', () {
      final s = stats(logs: logsOn(daysEndingAt(day(2026, 12, 17), 3)));
      expect(s.currentStreak, 0);
      expect(s.bestStreak, 3);
    });

    test('un hueco corta la racha; la mejor se conserva', () {
      final logs = {
        ...logsOn(daysEndingAt(day(2026, 12, 10), 6)), // 5–10 dic
        ...logsOn(daysEndingAt(today, 2)), // 18–19 dic
      };
      final s = stats(logs: logs);
      expect(s.currentStreak, 2);
      expect(s.bestStreak, 6);
    });

    test('count: solo cuentan los días que llegan a la meta', () {
      final logs = {
        dayKey(today): 8,
        dayKey(day(2026, 12, 18)): 8,
        dayKey(day(2026, 12, 17)): 7, // se quedó corto
        dayKey(day(2026, 12, 16)): 10,
      };
      final s = stats(type: HabitType.count, target: 8, logs: logs);
      expect(s.currentStreak, 2);
      expect(s.bestStreak, 2);
    });

    test('valor 0 guardado (check desmarcado) no cuenta', () {
      final logs = {dayKey(today): 0, dayKey(day(2026, 12, 18)): 1};
      expect(stats(logs: logs).currentStreak, 1);
    });

    test('la racha cruza el cambio de año', () {
      final now = day(2027, 1, 2);
      final s = stats(logs: logsOn(daysEndingAt(now, 5)), now: now);
      expect(s.currentStreak, 5);
    });

    test('días futuros no cuentan para la mejor racha', () {
      final logs = logsOn(daysEndingAt(day(2026, 12, 25), 4)); // 22–25 dic
      expect(stats(logs: logs).bestStreak, 0);
    });
  });

  group('racha semanal', () {
    // Semana actual: lun 14 – dom 20 dic 2026.
    test('semanas consecutivas cumplidas (lun–dom)', () {
      final logs = {
        // 3 días en cada una de las semanas del 30 nov, 7 dic y 14 dic.
        ...logsOn([day(2026, 11, 30), day(2026, 12, 2), day(2026, 12, 6)]),
        ...logsOn([day(2026, 12, 7), day(2026, 12, 8), day(2026, 12, 9)]),
        ...logsOn([day(2026, 12, 14), day(2026, 12, 15), day(2026, 12, 19)]),
      };
      final s = stats(period: HabitPeriod.weekly, target: 3, logs: logs);
      expect(s.currentStreak, 3);
      expect(s.bestStreak, 3);
    });

    test('semana en curso sin cumplir no rompe la racha', () {
      final logs = {
        ...logsOn([day(2026, 11, 30), day(2026, 12, 1)]),
        ...logsOn([day(2026, 12, 7), day(2026, 12, 13)]),
        ...logsOn([day(2026, 12, 14)]), // solo 1 de 2 esta semana
      };
      final s = stats(period: HabitPeriod.weekly, target: 2, logs: logs);
      expect(s.currentStreak, 2);
    });

    test('una semana sin cumplir corta la racha', () {
      final logs = {
        ...logsOn([day(2026, 11, 23), day(2026, 11, 24)]),
        ...logsOn([day(2026, 11, 30), day(2026, 12, 1)]),
        // semana del 7 dic: nada
        ...logsOn([day(2026, 12, 14), day(2026, 12, 15)]),
      };
      final s = stats(period: HabitPeriod.weekly, target: 2, logs: logs);
      expect(s.currentStreak, 1);
      expect(s.bestStreak, 2);
    });

    test('count semanal suma los días de la semana', () {
      final logs = {
        dayKey(day(2026, 12, 7)): 100,
        dayKey(day(2026, 12, 12)): 100, // semana del 7: 200
        dayKey(day(2026, 12, 14)): 150, // semana actual: 150 < 200
      };
      final s = stats(
        type: HabitType.count,
        period: HabitPeriod.weekly,
        target: 200,
        logs: logs,
      );
      expect(s.currentStreak, 1);
    });
  });

  group('cumplimiento del año', () {
    test('periodos cumplidos / transcurridos desde la creación', () {
      // Creado el 10 dic; hoy es 19 dic. Hecho 10–14 y hoy.
      final logs = {
        ...logsOn(daysEndingAt(day(2026, 12, 14), 5)),
        ...logsOn([today]),
      };
      final s = stats(createdAt: day(2026, 12, 10), logs: logs);
      expect(s.yearCompletion(2026), closeTo(6 / 10, 1e-9));
    });

    test('hoy sin cumplir no cuenta como transcurrido', () {
      final s = stats(
        createdAt: day(2026, 12, 10),
        logs: logsOn(daysEndingAt(day(2026, 12, 18), 9)), // 10–18
      );
      expect(s.yearCompletion(2026), 1.0);
    });

    test('creado en un año anterior cuenta desde el 1 de enero', () {
      final now = day(2027, 1, 4);
      final s = stats(
        createdAt: day(2025, 6, 1),
        logs: logsOn([day(2027, 1, 1), day(2027, 1, 2)]),
        now: now,
      );
      // 1–3 ene transcurridos (hoy, 4 ene, aún no se cumple): 2 de 3.
      expect(s.yearCompletion(2027), closeTo(2 / 3, 1e-9));
    });

    test('año pasado completo', () {
      final s = stats(
        createdAt: day(2025, 1, 1),
        logs: logsOn([day(2025, 3, 1)]),
      );
      expect(s.yearCompletion(2025), closeTo(1 / 365, 1e-9));
    });

    test('null si el hábito no existía o no ha transcurrido nada', () {
      expect(stats(createdAt: day(2026, 12, 19)).yearCompletion(2026), isNull);
      expect(stats().yearCompletion(2025), isNull);
      expect(stats().yearCompletion(2027), isNull);
    });

    test('semanal: semanas cumplidas / semanas transcurridas', () {
      // Creado el lun 23 nov. Semanas: 23 nov ✓, 30 nov ✗, 7 dic ✓,
      // 14 dic (en curso, sin cumplir) no cuenta.
      final logs = {
        ...logsOn([day(2026, 11, 23), day(2026, 11, 25)]),
        ...logsOn([day(2026, 12, 1)]),
        ...logsOn([day(2026, 12, 8), day(2026, 12, 9)]),
        ...logsOn([day(2026, 12, 15)]),
      };
      final s = stats(
        period: HabitPeriod.weekly,
        target: 2,
        createdAt: day(2026, 11, 23),
        logs: logs,
      );
      expect(s.yearCompletion(2026), closeTo(2 / 3, 1e-9));
    });
  });

  group('intensidad del heatmap', () {
    test('5 niveles: 0, 25, 50, 75, 100%', () {
      expect(heatLevel(0, 8), 0);
      expect(heatLevel(1, 8), 1); // 12% -> mínimo visible
      expect(heatLevel(2, 8), 1); // 25%
      expect(heatLevel(4, 8), 2); // 50%
      expect(heatLevel(6, 8), 3); // 75%
      expect(heatLevel(7, 8), 3); // 87%
      expect(heatLevel(8, 8), 4); // 100%
      expect(heatLevel(20, 8), 4); // se topa
    });

    test('check diario: marcado = máximo', () {
      final s = stats(logs: logsOn([today]));
      expect(s.levelOn(today), 4);
      expect(s.levelOn(day(2026, 12, 18)), 0);
    });

    test('semanal: meta diaria = meta / 7', () {
      final s = stats(
        type: HabitType.duration,
        period: HabitPeriod.weekly,
        target: 140, // 20 min por día
        logs: {
          dayKey(day(2026, 12, 14)): 10,
          dayKey(day(2026, 12, 15)): 20,
          dayKey(day(2026, 12, 16)): 15,
        },
      );
      expect(s.dailyTarget, 20);
      expect(s.levelOn(day(2026, 12, 14)), 2);
      expect(s.levelOn(day(2026, 12, 15)), 4);
      expect(s.levelOn(day(2026, 12, 16)), 3);
    });

    test('Sí/No semanal: un día marcado es el nivel máximo', () {
      final s = stats(
        period: HabitPeriod.weekly,
        target: 3,
        logs: logsOn([today]),
      );
      expect(s.levelOn(today), 4);
    });

    test('levelsForYear solo trae días del año con progreso', () {
      final s = stats(
        type: HabitType.count,
        target: 4,
        logs: {
          '2025-12-31': 4,
          '2026-01-01': 1,
          '2026-06-15': 0,
          '2026-12-19': 4,
        },
      );
      expect(s.levelsForYear(2026), {'2026-01-01': 1, '2026-12-19': 4});
    });
  });
}
