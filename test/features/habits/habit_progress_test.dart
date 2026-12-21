import 'package:flutter_test/flutter_test.dart';

import 'package:momentum/features/habits/data/tables.dart';
import 'package:momentum/features/habits/domain/habit_progress.dart';

HabitProgress progress(
  HabitType type,
  HabitPeriod period, {
  int target = 1,
  int today = 0,
  int week = 0,
}) => HabitProgress.of(
  type: type,
  period: period,
  target: target,
  todayValue: today,
  weekValue: week,
);

void main() {
  group('weekStart / weekEnd (lunes a domingo)', () {
    test('cualquier día cae en la semana de su lunes', () {
      // 2026-12-14 es lunes, 2026-12-20 es domingo.
      for (var d = 14; d <= 20; d++) {
        final date = DateTime(2026, 12, d, 18, 30);
        expect(weekStart(date), DateTime(2026, 12, 14), reason: 'día $d');
        expect(weekEnd(date), DateTime(2026, 12, 20), reason: 'día $d');
      }
    });

    test(
      'el domingo pertenece a la semana anterior, el lunes empieza otra',
      () {
        expect(weekStart(DateTime(2026, 12, 20)), DateTime(2026, 12, 14));
        expect(weekStart(DateTime(2026, 12, 21)), DateTime(2026, 12, 21));
      },
    );

    test('cruza meses y años', () {
      // 2027-01-01 es viernes.
      expect(weekStart(DateTime(2027, 1, 1)), DateTime(2026, 12, 28));
      expect(weekEnd(DateTime(2027, 1, 1)), DateTime(2027, 1, 3));
      // 2026-03-01 es domingo.
      expect(weekStart(DateTime(2026, 3, 1)), DateTime(2026, 2, 23));
    });
  });

  group('check', () {
    test('diario: pendiente con 0, hecho con 1', () {
      final p0 = progress(HabitType.check, HabitPeriod.daily, today: 0);
      expect(p0.fraction, 0);
      expect(p0.isCompleted, isFalse);
      expect(p0.doneToday, isFalse);

      final p1 = progress(HabitType.check, HabitPeriod.daily, today: 1);
      expect(p1.fraction, 1);
      expect(p1.isCompleted, isTrue);
      expect(p1.doneToday, isTrue);
    });

    test('diario: la meta siempre es 1 aunque venga otra', () {
      final p = progress(
        HabitType.check,
        HabitPeriod.daily,
        target: 5,
        today: 1,
      );
      expect(p.target, 1);
      expect(p.isCompleted, isTrue);
    });

    test('semanal: la meta son días por semana (gym 3 días)', () {
      // 2 días marcados en la semana, hoy no.
      final p = progress(
        HabitType.check,
        HabitPeriod.weekly,
        target: 3,
        today: 0,
        week: 2,
      );
      expect(p.target, 3);
      expect(p.value, 2);
      expect(p.fraction, closeTo(2 / 3, 1e-9));
      expect(p.isCompleted, isFalse);
      expect(p.doneToday, isFalse);
    });

    test('semanal: se cumple cuando los días marcados >= meta', () {
      final exact = progress(
        HabitType.check,
        HabitPeriod.weekly,
        target: 3,
        today: 1,
        week: 3,
      );
      expect(exact.isCompleted, isTrue);
      expect(exact.fraction, 1);

      final more = progress(
        HabitType.check,
        HabitPeriod.weekly,
        target: 3,
        today: 1,
        week: 5,
      );
      expect(more.isCompleted, isTrue);
      expect(more.fraction, 1);
    });

    test('semanal: marcar hoy el día que faltaba cumple la meta', () {
      final before = progress(
        HabitType.check,
        HabitPeriod.weekly,
        target: 3,
        today: 0,
        week: 2,
      );
      final after = before.withToday(1);
      expect(before.isCompleted, isFalse);
      expect(after.value, 3);
      expect(after.isCompleted, isTrue);

      // Y desmarcarlo lo regresa.
      expect(after.withToday(0).isCompleted, isFalse);
    });
  });

  group('effectiveTarget', () {
    test('check diario siempre 1', () {
      expect(effectiveTarget(HabitType.check, HabitPeriod.daily, 4), 1);
      expect(effectiveTarget(HabitType.check, HabitPeriod.daily, 0), 1);
    });

    test('check semanal entre 1 y 7 días', () {
      expect(effectiveTarget(HabitType.check, HabitPeriod.weekly, 3), 3);
      expect(effectiveTarget(HabitType.check, HabitPeriod.weekly, 0), 1);
      expect(effectiveTarget(HabitType.check, HabitPeriod.weekly, 10), 7);
    });

    test('count y duration respetan la meta (mínimo 1)', () {
      expect(effectiveTarget(HabitType.count, HabitPeriod.weekly, 200), 200);
      expect(effectiveTarget(HabitType.duration, HabitPeriod.daily, 165), 165);
      expect(effectiveTarget(HabitType.duration, HabitPeriod.daily, 0), 1);
    });
  });

  group('count', () {
    test('diario: porcentaje y completado', () {
      final p = progress(
        HabitType.count,
        HabitPeriod.daily,
        target: 8,
        today: 3,
      );
      expect(p.value, 3);
      expect(p.fraction, closeTo(3 / 8, 1e-9));
      expect(p.isCompleted, isFalse);

      final full = progress(
        HabitType.count,
        HabitPeriod.daily,
        target: 8,
        today: 8,
      );
      expect(full.fraction, 1);
      expect(full.isCompleted, isTrue);
    });

    test('pasarse de la meta topa el porcentaje en 1', () {
      final p = progress(
        HabitType.count,
        HabitPeriod.daily,
        target: 8,
        today: 12,
      );
      expect(p.fraction, 1);
      expect(p.isCompleted, isTrue);
    });

    test('diario ignora lo acumulado de la semana', () {
      final p = progress(
        HabitType.count,
        HabitPeriod.daily,
        target: 8,
        today: 2,
        week: 40,
      );
      expect(p.value, 2);
      expect(p.isCompleted, isFalse);
    });

    test('semanal usa el acumulado de la semana', () {
      final p = progress(
        HabitType.count,
        HabitPeriod.weekly,
        target: 200,
        today: 20,
        week: 120,
      );
      expect(p.value, 120);
      expect(p.fraction, closeTo(0.6, 1e-9));
      expect(p.isCompleted, isFalse);

      final done = progress(
        HabitType.count,
        HabitPeriod.weekly,
        target: 200,
        today: 50,
        week: 210,
      );
      expect(done.isCompleted, isTrue);
    });

    test('meta inválida (0) se trata como 1', () {
      final p = progress(HabitType.count, HabitPeriod.daily, target: 0);
      expect(p.target, 1);
      expect(p.fraction, 0);
    });
  });

  group('duration', () {
    test('diario en minutos', () {
      final p = progress(
        HabitType.duration,
        HabitPeriod.daily,
        target: 180,
        today: 45,
      );
      expect(p.fraction, closeTo(0.25, 1e-9));
      expect(p.isCompleted, isFalse);
      expect(
        progress(
          HabitType.duration,
          HabitPeriod.daily,
          target: 180,
          today: 180,
        ).isCompleted,
        isTrue,
      );
    });

    test('semanal en minutos', () {
      final p = progress(
        HabitType.duration,
        HabitPeriod.weekly,
        target: 300,
        today: 30,
        week: 300,
      );
      expect(p.fraction, 1);
      expect(p.isCompleted, isTrue);
    });
  });

  group('withToday (para detectar cuándo se cumple la meta)', () {
    test('diario: +1 que llega a la meta la cumple', () {
      final before = progress(
        HabitType.count,
        HabitPeriod.daily,
        target: 8,
        today: 7,
      );
      final after = before.withToday(8);
      expect(before.isCompleted, isFalse);
      expect(after.isCompleted, isTrue);
      expect(after.todayValue, 8);
    });

    test('semanal: cambia el acumulado según la diferencia de hoy', () {
      final before = progress(
        HabitType.duration,
        HabitPeriod.weekly,
        target: 200,
        today: 30,
        week: 190,
      );
      final after = before.withToday(45);
      expect(after.value, 205);
      expect(after.isCompleted, isTrue);
    });

    test('nunca baja de 0', () {
      final p = progress(
        HabitType.count,
        HabitPeriod.daily,
        target: 8,
        today: 2,
      ).withToday(-3);
      expect(p.todayValue, 0);
      expect(p.value, 0);
    });
  });
}
