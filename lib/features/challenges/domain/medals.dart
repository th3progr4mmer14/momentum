import '../../../shared/utils/day_key.dart';
import '../../habits/data/tables.dart';
import '../../habits/domain/day_completion.dart';
import '../../habits/domain/habit_progress.dart';
import '../../habits/domain/habit_stats.dart';

enum MedalCategory { challenge, streak, habitStreak, total, first }

const globalStreakMedals = [3, 7, 14, 30, 60, 100, 180, 365];
const habitStreakMedals = [7, 30, 100];
const totalMedals = [100, 500, 1000];

const firstHabitKey = 'first_habit';
const firstPerfectDayKey = 'first_perfect_day';
const firstChallengeKey = 'first_challenge';

/// Fila interna de Achievements (no es una medalla): el historial ya se
/// revisó una vez. Vive en la BD para que importar un respaldo viejo, que no
/// la trae, vuelva a dar en silencio lo ya ganado.
const historyCheckedKey = 'history_checked';

/// Una medalla, descrita por completo por su [key].
class Medal {
  final String key;
  final MedalCategory category;

  /// Días, semanas o registros. 0 en las "primeras veces".
  final int value;
  final bool weekly;

  /// Solo en retos; null = reto global.
  final int? habitId;

  const Medal._(
    this.key,
    this.category, {
    this.value = 0,
    this.weekly = false,
    this.habitId,
  });

  Medal.streak(int days)
    : this._('streak_$days', MedalCategory.streak, value: days);

  Medal.habitStreak(int days)
    : this._('habit_streak_$days', MedalCategory.habitStreak, value: days);

  Medal.total(int count)
    : this._('total_$count', MedalCategory.total, value: count);

  const Medal.first(String key) : this._(key, MedalCategory.first);

  static final _numbered = RegExp(r'^(streak|habit_streak|total)_(\d+)$');
  static final _challenge = RegExp(
    r'^challenge_(?:global|habit_(\d+))_(\d+)(w?)(?:_\d+)?$',
  );

  /// null si la llave no es una medalla (la marca interna, o algo de una
  /// versión más nueva).
  static Medal? parse(String key) {
    if (key == firstHabitKey ||
        key == firstPerfectDayKey ||
        key == firstChallengeKey) {
      return Medal.first(key);
    }
    if (_numbered.firstMatch(key) case final m?) {
      final n = int.parse(m[2]!);
      return switch (m[1]) {
        'streak' => Medal.streak(n),
        'habit_streak' => Medal.habitStreak(n),
        _ => Medal.total(n),
      };
    }
    if (_challenge.firstMatch(key) case final m?) {
      return Medal._(
        key,
        MedalCategory.challenge,
        value: int.parse(m[2]!),
        weekly: m[3] == 'w',
        habitId: m[1] == null ? null : int.parse(m[1]!),
      );
    }
    return null;
  }

  /// En qué orden se celebran varias a la vez: primero lo más importante.
  static int compare(Medal a, Medal b) {
    final c = a.category.index.compareTo(b.category.index);
    return c != 0 ? c : b.value.compareTo(a.value);
  }
}

/// Llave de la medalla de un reto. Repetir el mismo reto da otra medalla:
/// "challenge_habit_12_30", "challenge_habit_12_30_2"...
String challengeMedalKey({
  required int? habitId,
  required int length,
  required HabitPeriod period,
  required Set<String> taken,
}) {
  final who = habitId == null ? 'global' : 'habit_$habitId';
  final unit = period == HabitPeriod.weekly ? 'w' : '';
  final base = 'challenge_${who}_$length$unit';
  if (!taken.contains(base)) return base;
  var n = 2;
  while (taken.contains('${base}_$n')) {
    n++;
  }
  return '${base}_$n';
}

/// Un hábito con lo que hace falta para dar medallas.
typedef HabitFacts = ({String name, HabitStats stats, bool active});

/// Cuándo se ganó una medalla y con qué hábito.
typedef Earned = ({DateTime on, String? habitName});

DateTime _next(DateTime d) => DateTime(d.year, d.month, d.day + 1);

/// Fechas de los registros que llegaron a la meta de su día, en orden.
List<String> completedLogDays(Iterable<HabitFacts> habits) => [
  for (final h in habits)
    for (final e in h.stats.logs.entries)
      if (e.value >= dayGoal(h.stats.type, h.stats.period, h.stats.target))
        e.key,
]..sort();

/// Todas las medallas que merece el historial, con su fecha real. No incluye
/// las de retos: esas se dan al completarlos.
Map<String, Earned> earnedMedals(List<HabitFacts> habits, DateTime today) {
  final earned = <String, Earned>{};
  if (habits.isEmpty) return earned;

  final first = habits.reduce(
    (a, b) => b.stats.createdOn.isBefore(a.stats.createdOn) ? b : a,
  );
  earned[firstHabitKey] = (on: first.stats.createdOn, habitName: first.name);

  // Global: misma regla que el 🔥 de la pantalla principal.
  final active = [
    for (final h in habits)
      if (h.active) h.stats,
  ];
  var run = 0;
  for (
    var day = firstTrackedDay(active, today);
    !day.isAfter(today);
    day = _next(day)
  ) {
    run = dayCompletion(active, day).isPerfect ? run + 1 : 0;
    if (run == 1) {
      earned.putIfAbsent(firstPerfectDayKey, () => (on: day, habitName: null));
    }
    if (globalStreakMedals.contains(run)) {
      earned.putIfAbsent('streak_$run', () => (on: day, habitName: null));
    }
  }

  // Cualquier hábito diario (los semanales no llevan racha en días).
  for (final h in habits) {
    if (h.stats.period != HabitPeriod.daily) continue;
    var run = 0;
    for (
      var day = firstTrackedDay([h.stats], today);
      !day.isAfter(today);
      day = _next(day)
    ) {
      run = h.stats.isPeriodCompleted(day) ? run + 1 : 0;
      if (!habitStreakMedals.contains(run)) continue;
      final key = 'habit_streak_$run';
      if (earned[key]?.on.isAfter(day) ?? true) {
        earned[key] = (on: day, habitName: h.name);
      }
    }
  }

  final days = completedLogDays(habits);
  for (final n in totalMedals) {
    if (days.length >= n) {
      earned['total_$n'] = (on: parseDayKey(days[n - 1]), habitName: null);
    }
  }
  return earned;
}

/// Siguiente medalla de racha para una racha de [streak]; null si ya no hay.
int? nextStreakMilestone(int streak) =>
    globalStreakMedals.where((n) => n > streak).firstOrNull;

/// Una medalla por ganar y cuánto le falta (null en las "primeras veces").
typedef LockedMedal = ({Medal medal, int? left});

/// Lo siguiente de cada categoría.
List<LockedMedal> nextMedals({
  required Set<String> unlocked,
  required int globalStreak,
  required int habitStreak,
  required int completedLogs,
}) {
  LockedMedal? next(List<int> steps, Medal Function(int) of, int have) {
    for (final n in steps) {
      final medal = of(n);
      // Al menos 1: el valor puede ir un instante por delante de la BD.
      if (!unlocked.contains(medal.key)) {
        return (medal: medal, left: n > have ? n - have : 1);
      }
    }
    return null;
  }

  return [
    for (final key in const [
      firstHabitKey,
      firstPerfectDayKey,
      firstChallengeKey,
    ])
      if (!unlocked.contains(key)) (medal: Medal.first(key), left: null),
    ?next(globalStreakMedals, Medal.streak, globalStreak),
    ?next(habitStreakMedals, Medal.habitStreak, habitStreak),
    ?next(totalMedals, Medal.total, completedLogs),
  ];
}
