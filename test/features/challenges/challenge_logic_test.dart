import 'package:flutter_test/flutter_test.dart';

import 'package:momentum/features/challenges/domain/challenge_progress.dart';
import 'package:momentum/features/challenges/domain/challenge_suggestions.dart';
import 'package:momentum/features/challenges/domain/medals.dart';
import 'package:momentum/features/habits/data/tables.dart';
import 'package:momentum/features/habits/domain/habit_stats.dart';
import 'package:momentum/shared/utils/day_key.dart';

void main() {
  final today = DateTime(2026, 12, 19); // sábado; la semana empezó el 14
  DateTime dec(int d) => DateTime(2026, 12, d);

  ChallengeProgress progress(
    int start,
    int length,
    Iterable<int> done, {
    HabitPeriod period = HabitPeriod.daily,
  }) => ChallengeProgress.of(
    start: dec(start),
    length: length,
    period: period,
    today: today,
    isDone: (d) => done.contains(d.day),
  );

  group('reto diario', () {
    test('hoy sin cumplir no lo rompe', () {
      final p = progress(15, 7, [15, 16, 17, 18]);
      expect(p.isFailed, isFalse);
      expect(p.isCompleted, isFalse);
      expect((p.done, p.current, p.left), (4, 5, 3));
    });

    test('se completa al cumplir el último día, no antes', () {
      expect(progress(13, 7, [13, 14, 15, 16, 17, 18]).isCompleted, isFalse);
      expect(progress(13, 7, [13, 14, 15, 16, 17, 18, 19]).isCompleted, isTrue);
    });

    test('un día pasado sin cumplir lo corta, con su fecha', () {
      final p = progress(10, 30, [10, 11, 13, 14]);
      expect(p.failedOn, dec(12));
      expect(p.isCompleted, isFalse);
      expect(failedPeriodNumber(dec(10), p.failedOn!, HabitPeriod.daily), 3);
    });

    test('ya terminado: lo que pase después no importa', () {
      expect(progress(1, 3, [1, 2, 3]).isCompleted, isTrue);
    });

    test('último periodo: solo si toca hoy y falta cumplirlo', () {
      const almost = [13, 14, 15, 16, 17, 18];
      expect(progress(13, 7, almost).isLastPeriod, isTrue);
      expect(progress(13, 7, [...almost, 19]).isLastPeriod, isFalse);
      expect(progress(13, 7, almost.skip(1)).isLastPeriod, isFalse);
      expect(progress(13, 8, almost).isLastPeriod, isFalse);
      const weekly = HabitPeriod.weekly;
      expect(progress(7, 2, [7], period: weekly).isLastPeriod, isTrue);
      expect(progress(7, 3, [7], period: weekly).isLastPeriod, isFalse);
    });

    test('empieza mañana', () {
      final p = progress(20, 7, []);
      expect((p.current, p.done, p.isFailed), (0, 0, false));
    });
  });

  group('reto semanal', () {
    const weekly = HabitPeriod.weekly;

    test('la semana en curso no lo rompe; una pasada sí', () {
      // Lunes: 30 nov, 7 dic y 14 dic (en curso).
      final p = progress(7, 2, [7], period: weekly);
      expect((p.done, p.current, p.isFailed), (1, 2, false));
      expect(progress(7, 2, [7, 14], period: weekly).isCompleted, isTrue);

      final cut = progress(7, 2, [14], period: weekly);
      expect(cut.failedOn, dec(7));
      expect(failedPeriodNumber(dec(7), dec(14), weekly), 2);
    });

    test('empieza en lunes y termina en domingo', () {
      expect(challengeStart(today, weekly, now: true), dec(14));
      expect(challengeStart(today, weekly, now: false), dec(21));
      expect(defaultChallengeStart(today, weekly), dec(21));
      expect(defaultChallengeStart(dec(14), weekly), dec(14));
      expect(challengeEnd(dec(14), 2, weekly), dec(27));
      expect(challengeEnd(dec(1), 7, HabitPeriod.daily), dec(7));
    });
  });

  test('hitos sin amontonarse; el último es la meta', () {
    expect(challengeMilestones(30, HabitPeriod.daily), [7, 14, 21, 30]);
    expect(challengeMilestones(7, HabitPeriod.daily), [4, 7]);
    expect(challengeMilestones(2, HabitPeriod.daily), [1, 2]);
    expect(challengeMilestones(12, HabitPeriod.weekly), [4, 8, 12]);
    for (var n = 2; n <= 365; n++) {
      final m = challengeMilestones(n, HabitPeriod.daily);
      expect(m.last, n);
      for (var i = 1; i < m.length; i++) {
        expect(m[i] - m[i - 1], greaterThanOrEqualTo(n * 0.1));
      }
    }
  });

  HabitStats stats(
    Iterable<DateTime> done, {
    DateTime? createdAt,
    HabitPeriod period = HabitPeriod.daily,
    HabitType type = HabitType.check,
    int target = 1,
    int value = 1,
  }) => HabitStats(
    type: type,
    period: period,
    target: target,
    createdAt: createdAt ?? DateTime(2026, 11),
    logs: {for (final d in done) dayKey(d): value},
    today: today,
  );

  /// [count] días seguidos terminando el [last] de diciembre.
  List<DateTime> run(int count, int last) => [
    for (var i = 0; i < count; i++) dec(last - i),
  ];

  group('medallas del historial', () {
    Map<String, Earned> of(List<HabitStats> s, {List<bool>? active}) =>
        earnedMedals([
          for (final (i, x) in s.indexed)
            (name: 'H$i', stats: x, active: active?[i] ?? true),
        ], today);

    test('sin hábitos, ninguna', () => expect(of([]), isEmpty));

    test('primer hábito y primer día perfecto, con su fecha', () {
      final m = of([
        stats([dec(5)], createdAt: dec(3)),
      ]);
      expect(m.keys, unorderedEquals([firstHabitKey, firstPerfectDayKey]));
      expect(m[firstHabitKey]!.on, dec(3));
      expect(m[firstPerfectDayKey]!.on, dec(5));
    });

    test('racha global: exige todos los activos; archivados no cuentan', () {
      final a = stats(run(8, 18), createdAt: dec(1));
      final b = stats(run(3, 18), createdAt: dec(1));
      expect(of([a, b])['streak_3']!.on, dec(18));
      expect(of([a, b]), isNot(contains('streak_7')));
      final archived = of([a, b], active: [true, false]);
      expect(archived['streak_7']!.on, dec(17));
    });

    test('racha de un hábito: la primera vez, y con su nombre', () {
      final m = of([
        stats(run(7, 18), createdAt: dec(1)),
        stats(run(7, 10), createdAt: dec(1)),
      ]);
      expect(m['habit_streak_7'], (on: dec(10), habitName: 'H1'));
      expect(m, isNot(contains('habit_streak_30')));
    });

    test('un semanal no da racha en días', () {
      final weekly = stats(run(20, 18), period: HabitPeriod.weekly);
      expect(of([weekly]).keys.where((k) => k.contains('streak')), isEmpty);
    });

    test('totales: solo registros que llegaron a su meta', () {
      final days = run(100, 18);
      final full = stats(days, type: HabitType.count, target: 8, value: 8);
      final half = stats(days, type: HabitType.count, target: 8, value: 7);
      expect(of([full])['total_100']!.on, dec(18));
      expect(of([half]), isNot(contains('total_100')));
    });
  });

  group('llaves', () {
    test('todas se leen; lo demás no es una medalla', () {
      for (final key in [
        for (final n in globalStreakMedals) Medal.streak(n).key,
        for (final n in habitStreakMedals) Medal.habitStreak(n).key,
        for (final n in totalMedals) Medal.total(n).key,
        firstHabitKey,
        firstPerfectDayKey,
        firstChallengeKey,
      ]) {
        expect(Medal.parse(key)?.key, key);
      }
      final c = Medal.parse('challenge_habit_12_30')!;
      expect((c.habitId, c.value, c.weekly), (12, 30, false));
      final w = Medal.parse('challenge_global_4w_2')!;
      expect((w.habitId, w.value, w.weekly), (null, 4, true));
      expect(Medal.parse(historyCheckedKey), isNull);
      expect(Medal.parse('otra_cosa'), isNull);
    });

    test('repetir un reto da otra llave', () {
      String key(Set<String> taken) => challengeMedalKey(
        habitId: 12,
        length: 30,
        period: HabitPeriod.daily,
        taken: taken,
      );
      expect(key({}), 'challenge_habit_12_30');
      expect(key({'challenge_habit_12_30'}), 'challenge_habit_12_30_2');
      expect(
        key({'challenge_habit_12_30', 'challenge_habit_12_30_2'}),
        'challenge_habit_12_30_3',
      );
    });

    test('siguientes: una por categoría y cuánto falta', () {
      final next = nextMedals(
        unlocked: {firstHabitKey, 'streak_3', 'total_100'},
        globalStreak: 5,
        habitStreak: 6,
        completedLogs: 320,
      );
      expect(
        {for (final m in next) m.medal.key: m.left},
        {
          firstPerfectDayKey: null,
          firstChallengeKey: null,
          'streak_7': 2,
          'habit_streak_7': 1,
          'total_500': 180,
        },
      );
    });

    test('siguiente hito de la racha', () {
      expect(nextStreakMilestone(0), 3);
      expect(nextStreakMilestone(7), 14);
      expect(nextStreakMilestone(365), isNull);
    });
  });

  group('sugerencias', () {
    List<ChallengeSuggestion> suggest(
      Map<int, HabitStats> habits, {
      Set<int> busy = const {},
      bool globalBusy = false,
    }) => suggestChallenges(
      habits: habits,
      busy: busy,
      globalBusy: globalBusy,
      today: today,
    );

    final strong = stats(run(11, 18));
    final weak = stats([dec(2)]);

    test('mejor racha, peor hábito y días perfectos', () {
      final s = suggest({1: strong, 2: weak});
      expect(s.map((x) => x.kind), [
        SuggestionKind.keepGoing,
        SuggestionKind.recover,
        SuggestionKind.perfectDays,
      ]);
      expect((s[0].habitId, s[0].streak, s[0].length), (1, 11, 21));
      expect((s[1].habitId, s[1].length, s[1].start), (2, 7, today));
      expect(s[2].habitId, isNull);
    });

    test('alargar la racha cuenta los días que ya llevas', () {
      final s = suggest({1: strong}).first;
      expect(s.start, dec(8));
      final p = ChallengeProgress.of(
        start: s.start,
        length: s.length,
        period: s.period,
        today: today,
        isDone: strong.isPeriodCompleted,
      );
      expect((p.done, p.isFailed), (11, false));
      // Con hoy ya cumplido, igual.
      expect(streakStart(stats(run(5, 19))), dec(15));
    });

    test('no sugiere lo que ya tiene reto', () {
      final s = suggest({1: strong, 2: weak}, busy: {1, 2}, globalBusy: true);
      expect(s, isEmpty);
    });

    test('un hábito recién creado, sin historial', () {
      final s = suggest({1: stats([], createdAt: today)});
      expect(s.map((x) => x.kind), [
        SuggestionKind.perfectDays,
        SuggestionKind.fresh,
      ]);
    });
  });
}
