import '../../habits/data/tables.dart';
import '../../habits/domain/habit_progress.dart';

/// Duraciones que se ofrecen, en días o en semanas.
const dailyDurations = [7, 21, 30, 60, 90];
const weeklyDurations = [2, 4, 8, 12, 26];
const int minChallengeLength = 2;
const int maxDailyLength = 365;
const int maxWeeklyLength = 52;

int maxChallengeLength(HabitPeriod period) =>
    period == HabitPeriod.weekly ? maxWeeklyLength : maxDailyLength;

List<int> challengeDurations(HabitPeriod period) =>
    period == HabitPeriod.weekly ? weeklyDurations : dailyDurations;

DateTime _addPeriods(DateTime d, int n, HabitPeriod period) => DateTime(
  d.year,
  d.month,
  d.day + n * (period == HabitPeriod.weekly ? 7 : 1),
);

/// Primer día de un reto que empieza ahora o en el siguiente periodo.
DateTime challengeStart(
  DateTime today,
  HabitPeriod period, {
  required bool now,
}) {
  final current = period == HabitPeriod.weekly
      ? weekStart(today)
      : DateTime(today.year, today.month, today.day);
  return now ? current : _addPeriods(current, 1, period);
}

/// Inicio por defecto (sugerencias y reintentos): hoy. Un semanal espera al
/// lunes, para no arrancar con una semana a medias.
DateTime defaultChallengeStart(DateTime today, HabitPeriod period) =>
    challengeStart(
      today,
      period,
      now: period == HabitPeriod.daily || today.weekday == DateTime.monday,
    );

/// Último día de un reto (domingo de la última semana en semanales).
DateTime challengeEnd(DateTime start, int length, HabitPeriod period) {
  final next = _addPeriods(start, length, period);
  return DateTime(next.year, next.month, next.day - 1);
}

/// Cómo va un reto.
class ChallengeProgress {
  final int length;

  /// Periodos cumplidos, contando el actual si ya se cumplió.
  final int done;

  /// Periodo en curso, desde 1. 0 = aún no empieza.
  final int current;

  /// Primer periodo que no se cumplió: su inicio.
  final DateTime? failedOn;

  const ChallengeProgress({
    required this.length,
    required this.done,
    required this.current,
    this.failedOn,
  });

  bool get isFailed => failedOn != null;

  /// El periodo en curso es el último y aún falta cumplirlo.
  bool get isLastPeriod => current == length && !isCompleted && !isFailed;

  bool get isCompleted => !isFailed && done >= length;
  int get left => length - done;

  /// [isDone] dice si se cumplió el periodo que empieza ese día. El periodo
  /// en curso no rompe el reto: solo cuenta si ya se cumplió.
  factory ChallengeProgress.of({
    required DateTime start,
    required int length,
    required HabitPeriod period,
    required DateTime today,
    required bool Function(DateTime periodStart) isDone,
  }) {
    final now = challengeStart(today, period, now: true);
    var done = 0;
    var current = 0;
    for (var i = 0; i < length; i++) {
      final p = _addPeriods(start, i, period);
      if (p.isAfter(now)) break;
      current = i + 1;
      if (isDone(p)) {
        done++;
      } else if (p.isBefore(now)) {
        return ChallengeProgress(
          length: length,
          done: done,
          current: current,
          failedOn: p,
        );
      }
    }
    return ChallengeProgress(length: length, done: done, current: current);
  }
}

/// En qué día (o semana) se cortó un reto fallido, desde 1.
int failedPeriodNumber(DateTime start, DateTime failedOn, HabitPeriod period) {
  final days = DateTime.utc(
    failedOn.year,
    failedOn.month,
    failedOn.day,
  ).difference(DateTime.utc(start.year, start.month, start.day)).inDays;
  return days ~/ (period == HabitPeriod.weekly ? 7 : 1) + 1;
}

/// Hitos que se marcan en la barra, sin amontonarlos. El último es la meta.
List<int> challengeMilestones(int length, HabitPeriod period) {
  final marks = length <= 7
      ? [(length / 2).ceil()]
      : period == HabitPeriod.weekly
      ? const [4, 8, 12, 26]
      : const [7, 14, 21, 30, 60, 90, 180];
  final kept = [length];
  for (final m in marks.reversed) {
    if (m < length && kept.last - m >= length * 0.1) kept.add(m);
  }
  return kept.reversed.toList();
}
