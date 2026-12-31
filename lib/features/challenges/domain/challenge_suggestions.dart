import '../../habits/data/tables.dart';
import '../../habits/domain/habit_stats.dart';
import '../../stats/domain/stats_report.dart';
import 'challenge_progress.dart';

enum SuggestionKind {
  /// Lleva buena racha: alargarla (los días que lleva ya cuentan).
  keepGoing,

  /// El de peor % del último mes: un reto corto.
  recover,

  /// Días perfectos.
  perfectDays,

  /// Relleno: un hábito sin reto.
  fresh,
}

class ChallengeSuggestion {
  final SuggestionKind kind;

  /// null = reto global.
  final int? habitId;
  final HabitPeriod period;
  final int length;
  final DateTime start;

  /// Racha actual (solo keepGoing).
  final int streak;

  const ChallengeSuggestion({
    required this.kind,
    required this.habitId,
    required this.period,
    required this.length,
    required this.start,
    this.streak = 0,
  });
}

/// Racha mínima para proponer alargarla.
const int _minStreak = 3;

/// Primer día de la racha actual de [s].
DateTime streakStart(HabitStats s) {
  final weekly = s.period == HabitPeriod.weekly;
  final current = challengeStart(s.today, s.period, now: true);
  final back = s.currentStreak - (s.isPeriodCompleted(current) ? 1 : 0);
  return DateTime(
    current.year,
    current.month,
    current.day - back * (weekly ? 7 : 1),
  );
}

/// Hasta 3 retos según los datos. [habits] son los activos; [busy], los que
/// ya tienen un reto en curso.
List<ChallengeSuggestion> suggestChallenges({
  required Map<int, HabitStats> habits,
  required Set<int> busy,
  required bool globalBusy,
  required DateTime today,
}) {
  final free = {
    for (final e in habits.entries)
      if (!busy.contains(e.key)) e.key: e.value,
  };
  final result = <ChallengeSuggestion>[];

  int? target(HabitStats s, int streak) => [
    ...challengeDurations(s.period),
    if (s.period == HabitPeriod.daily) ...[180, 365] else 52,
  ].where((n) => n > streak).firstOrNull;

  // Compara en días: 4 semanas seguidas son más que 11 días.
  int weight(HabitStats s) =>
      s.currentStreak * (s.period == HabitPeriod.weekly ? 7 : 1);
  final streaks =
      free.entries
          .where(
            (e) =>
                e.value.currentStreak >= _minStreak &&
                target(e.value, e.value.currentStreak) != null,
          )
          .toList()
        ..sort((a, b) => weight(b.value).compareTo(weight(a.value)));
  if (streaks.firstOrNull case final e?) {
    final streak = e.value.currentStreak;
    result.add(
      ChallengeSuggestion(
        kind: SuggestionKind.keepGoing,
        habitId: e.key,
        period: e.value.period,
        length: target(e.value, streak)!,
        start: streakStart(e.value),
        streak: streak,
      ),
    );
    free.remove(e.key);
  }

  final range = StatsPeriod.month.rangeAt(today);
  int? worst;
  var worstFraction = 1.0;
  for (final e in free.entries) {
    final c = Completion.of(opportunitiesOf(StatsHabit(e.value), range));
    final f = c.fraction;
    if (f != null && f < worstFraction) {
      worst = e.key;
      worstFraction = f;
    }
  }
  if (worst != null) {
    final period = free.remove(worst)!.period;
    result.add(
      ChallengeSuggestion(
        kind: SuggestionKind.recover,
        habitId: worst,
        period: period,
        length: challengeDurations(period).first,
        start: defaultChallengeStart(today, period),
      ),
    );
  }

  final hasDaily = habits.values.any((s) => s.period == HabitPeriod.daily);
  if (!globalBusy && hasDaily) {
    result.add(
      ChallengeSuggestion(
        kind: SuggestionKind.perfectDays,
        habitId: null,
        period: HabitPeriod.daily,
        length: dailyDurations.first,
        start: defaultChallengeStart(today, HabitPeriod.daily),
      ),
    );
  }

  for (final e in free.entries) {
    if (result.length >= 3) break;
    result.add(
      ChallengeSuggestion(
        kind: SuggestionKind.fresh,
        habitId: e.key,
        period: e.value.period,
        length: challengeDurations(e.value.period)[1],
        start: defaultChallengeStart(today, e.value.period),
      ),
    );
  }
  return result;
}
