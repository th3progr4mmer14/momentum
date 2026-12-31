import 'package:flutter_test/flutter_test.dart';

import 'package:momentum/features/habits/data/tables.dart';
import 'package:momentum/features/habits/domain/day_completion.dart';
import 'package:momentum/features/habits/domain/habit_stats.dart';
import 'package:momentum/features/stats/domain/stats_report.dart';
import 'package:momentum/shared/utils/day_key.dart';

void main() {
  final today = DateTime(2026, 12, 19); // sábado; la semana empezó el 14
  DateTime dec(int d) => DateTime(2026, 12, d);
  DateRange range(int from, int to) => DateRange(dec(from), dec(to));

  /// Hábito con los días de diciembre [done] cumplidos.
  StatsHabit habit(
    Iterable<int> done, {
    HabitPeriod period = HabitPeriod.daily,
    int target = 1,
    DateTime? createdAt,
    int? archivedOn,
    Map<String, DateTime> completedAt = const {},
  }) => StatsHabit(
    HabitStats(
      type: HabitType.check,
      period: period,
      target: target,
      createdAt: createdAt ?? DateTime(2026, 11),
      logs: {for (final d in done) dayKey(dec(d)): 1},
      today: today,
    ),
    archivedOn: archivedOn == null ? null : dec(archivedOn),
    completedAt: completedAt,
  );

  Completion of(StatsHabit h, DateRange r) =>
      Completion.of(opportunitiesOf(h, r));

  StatsReport report(List<StatsHabit> h, DateRange r, {bool single = false}) =>
      StatsReport.of(h, r, today, single: single);

  group('rangos', () {
    test('días de cada periodo', () {
      expect(StatsPeriod.week.rangeAt(today), range(13, 19));
      expect(StatsPeriod.month.rangeAt(today).days, 28);
      expect(StatsPeriod.quarter.rangeAt(today).days, 91);
      expect(StatsPeriod.year.rangeAt(today).from, DateTime(2026));
    });

    test('el anterior dura lo mismo y termina justo antes', () {
      expect(range(13, 19).previous, range(6, 12));
      final month = StatsPeriod.month.rangeAt(today);
      expect(month.previous.days, 28);
      expect(month.previous.to, DateTime(2026, 11, 21));
    });
  });

  group('oportunidades diarias', () {
    test('una por día; hoy sin cumplir no cuenta', () {
      final h = habit([13, 14, 15]);
      expect(of(h, range(13, 19)), const Completion(3, 6));
      expect(
        of(habit([13, 14, 15, 19]), range(13, 19)),
        const Completion(4, 7),
      );
    });

    test('creado a mitad del periodo: cuenta desde ese día', () {
      final h = habit([17], createdAt: dec(16));
      expect(of(h, range(13, 19)), const Completion(1, 3)); // 16, 17, 18
    });

    test('creado después del periodo: nada', () {
      final c = of(habit([], createdAt: dec(16)), range(6, 12));
      expect(c.total, 0);
      expect(c.fraction, isNull);
      expect(c.percent, isNull);
    });

    test('archivado: deja de contar después de ese día', () {
      final h = habit([13, 14], archivedOn: 15);
      // El 15 se archivó sin cumplirse: tampoco cuenta.
      expect(of(h, range(13, 19)), const Completion(2, 2));
      expect(
        of(habit([13, 15], archivedOn: 15), range(13, 19)),
        const Completion(2, 3),
      );
    });
  });

  group('oportunidades semanales', () {
    StatsHabit weekly(
      Iterable<int> done, {
      DateTime? createdAt,
      int? archivedOn,
    }) => habit(
      done,
      period: HabitPeriod.weekly,
      target: 3,
      createdAt: createdAt,
      archivedOn: archivedOn,
    );

    test('una por semana completa; la actual solo si ya se cumplió', () {
      // 30 nov–6 dic: no cumplida. 7–13: cumplida. 14–20: en curso.
      expect(of(weekly([7, 8, 9, 14]), range(1, 19)), const Completion(1, 2));
      expect(
        of(weekly([7, 8, 9, 14, 15, 16]), range(1, 19)),
        const Completion(2, 3),
      );
    });

    test('cada semana cae en un solo periodo (el de su domingo)', () {
      final h = weekly([7, 8, 9]);
      expect(of(h, range(13, 19)), const Completion(1, 1));
      expect(of(h, range(6, 12)), const Completion(0, 1)); // 30 nov–6 dic
    });

    test('la semana de creación solo cuenta si se cumplió', () {
      expect(of(weekly([10], createdAt: dec(9)), range(1, 19)).total, 0);
      expect(
        of(weekly([10, 11, 12], createdAt: dec(9)), range(1, 19)),
        const Completion(1, 1),
      );
    });

    test('la semana en que se archivó solo cuenta si se cumplió', () {
      expect(
        of(weekly([1, 2, 3], archivedOn: 9), range(1, 19)),
        const Completion(1, 1),
      );
      expect(
        of(weekly([7, 8, 9], archivedOn: 9), range(1, 19)),
        const Completion(1, 2),
      );
    });
  });

  group('fecha de archivado', () {
    DateTime? day({bool archived = true, DateTime? at, DayValues? logs}) =>
        archivedDay(
          archived: archived,
          archivedAt: at,
          createdAt: DateTime(2026, 12, 1, 9),
          logs: logs ?? const {},
        );

    test('activo, con fecha, y sin ella', () {
      expect(day(archived: false), isNull);
      expect(day(at: DateTime(2026, 12, 5, 18)), dec(5));
      expect(
        day(logs: {'2026-12-08': 2, '2026-12-03': 1, '2026-12-10': 0}),
        dec(8),
      );
      expect(day(), dec(1));
    });
  });

  group('comparación', () {
    test('diferencia en puntos contra el periodo anterior', () {
      // Anterior (6–12): 3 de 7 = 43%. Actual (13–18): 6 de 6 = 100%.
      final r = report([
        habit([6, 7, 8, 13, 14, 15, 16, 17, 18]),
      ], range(13, 19));
      expect(r.current, const Completion(6, 6));
      expect(r.current.missed, 0);
      expect(r.previous, const Completion(3, 7));
      expect(r.delta, 57);
    });

    test('puede bajar, y suma varios hábitos', () {
      final r = report([
        habit([6, 7, 8, 9, 10, 11, 12]),
        habit([13, 14, 15]),
      ], range(13, 19));
      expect(r.previous.percent, 50);
      expect(r.current, const Completion(3, 12));
      expect(r.delta, -25);
    });

    test('periodo anterior sin datos: sin diferencia', () {
      final r = report([
        habit([14], createdAt: dec(13)),
      ], range(13, 19));
      expect(r.previous.percent, isNull);
      expect(r.current.percent, 17);
      expect(r.delta, isNull);
    });

    test('sin hábitos: todo vacío', () {
      final r = report([], range(13, 19));
      expect(r.current.percent, isNull);
      expect(r.delta, isNull);
      expect(r.streaks, HabitStreaks.zero);
      expect(r.weekdays.hasData, isFalse);
      expect(r.times, isNull);
    });
  });

  group('racha', () {
    final a = habit([1, 2, 3, 4, 5, 17, 18], createdAt: dec(1));
    final b = habit([2, 3, 4, 18], createdAt: dec(1));

    test('de un hábito', () {
      final r = report([a], range(13, 19), single: true);
      expect(r.streaks, const HabitStreaks(current: 2, best: 5));
      expect(r.streakLeft, 3);
    });

    test('global: solo días con todo cumplido', () {
      final r = report([a, b], range(13, 19));
      expect(r.streaks, const HabitStreaks(current: 1, best: 3));
      expect(r.streakLeft, 2);
    });

    test('global: un archivado no la rompe', () {
      final old = habit([], createdAt: dec(1), archivedOn: 10);
      expect(report([a, old], range(13, 19)).streaks.current, 2);
    });

    test('mejor global sin hábitos es 0', () {
      expect(bestGlobalStreak(const [], today), 0);
    });
  });

  group('patrón por día', () {
    test('% de lunes a domingo, mejor y peor', () {
      // Dos semanas completas, 30 nov–13 dic.
      final r = report([
        habit([1, 2, 3, 4, 7, 8, 9, 10, 5]),
        habit([1, 8], period: HabitPeriod.weekly), // no cuenta
      ], DateRange(DateTime(2026, 11, 30), dec(13)));
      final p = r.weekdays;
      expect(p.days.map((d) => d.percent), [50, 100, 100, 100, 50, 50, 0]);
      expect(p.best, [1, 2, 3]);
      expect(p.hardest, 6);
    });

    test('todos iguales: ni mejor ni peor', () {
      final p = report([habit([])], range(1, 14)).weekdays;
      expect(p.hasData, isTrue);
      expect(p.best, isEmpty);
      expect(p.hardest, isNull);
    });

    test('solo semanales: sin datos', () {
      final h = habit([1, 8], period: HabitPeriod.weekly);
      expect(report([h], range(1, 19)).weekdays.hasData, isFalse);
    });
  });

  group('momento del día', () {
    List<DateTime> at(List<int> hours) => [
      for (final h in hours) DateTime(2026, 12, 1, h, 59),
    ];

    test('menos de 10 registros: sin datos suficientes', () {
      expect(TimePattern.of(at(List.filled(9, 8))), isNull);
      expect(TimePattern.of(at(List.filled(10, 8))), isNotNull);
    });

    test('franjas (con sus bordes) y hora pico', () {
      final p = TimePattern.of(at([0, 5, 6, 11, 12, 17, 18, 23, 20, 20]))!;
      expect(p.counts, {
        DaySlot.night: 2,
        DaySlot.morning: 2,
        DaySlot.afternoon: 2,
        DaySlot.evening: 4,
      });
      expect(p.peakHour, 20);
      expect(p.total, 10);
    });

    test('empate: la hora más temprana', () {
      final p = TimePattern.of(
        at([...List.filled(5, 21), ...List.filled(5, 7)]),
      )!;
      expect(p.peakHour, 7);
    });

    test('ignora lo marcado otro día y lo que está fuera del rango', () {
      final h = habit(
        [],
        completedAt: {
          '2026-12-15': DateTime(2026, 12, 15, 8),
          '2026-12-16': DateTime(2026, 12, 17, 9), // marcado al día siguiente
          '2026-12-02': DateTime(2026, 12, 2, 10),
        },
      );
      expect(completionTimes(h, range(13, 19)), [DateTime(2026, 12, 15, 8)]);
    });
  });
}
