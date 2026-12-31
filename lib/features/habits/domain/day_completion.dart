import '../../../shared/utils/day_key.dart';
import '../data/tables.dart';
import 'habit_stats.dart';

/// Hábitos cumplidos de un día: "3 de 5".
///
/// Solo cuentan los DIARIOS: un semanal no tiene un día fijo, así que no
/// puede dejar un día incompleto.
class DayCompletion {
  final int done;
  final int total;

  const DayCompletion({required this.done, required this.total});

  static const empty = DayCompletion(done: 0, total: 0);

  double get fraction => total == 0 ? 0 : done / total;

  /// Todos cumplidos (y había al menos uno).
  bool get isPerfect => total > 0 && done == total;

  @override
  bool operator ==(Object other) =>
      other is DayCompletion && other.done == done && other.total == total;

  @override
  int get hashCode => Object.hash(done, total);

  @override
  String toString() => 'DayCompletion($done/$total)';
}

/// ¿El hábito cuenta para el % de [day]? Los diarios, desde el día en que se
/// crearon (o antes, si registraste progreso de un día anterior).
bool countsOn(HabitStats s, DateTime day) =>
    s.period == HabitPeriod.daily &&
    (!s.createdOn.isAfter(day) || s.valueOn(day) > 0);

DayCompletion dayCompletion(Iterable<HabitStats> stats, DateTime day) {
  var done = 0;
  var total = 0;
  for (final s in stats) {
    if (!countsOn(s, day)) continue;
    total++;
    if (s.isPeriodCompleted(day)) done++;
  }
  return DayCompletion(done: done, total: total);
}

/// Días seguidos, hasta [today], en que se cumplieron TODOS los hábitos
/// diarios. Si hoy aún no está completo la racha no se rompe: se cuenta
/// desde ayer. Un día sin hábitos (antes de crear el primero) la termina.
int globalStreak(Iterable<HabitStats> stats, DateTime today) {
  final all = stats.toList();
  DateTime prev(DateTime d) => DateTime(d.year, d.month, d.day - 1);

  var day = DateTime(today.year, today.month, today.day);
  if (!dayCompletion(all, day).isPerfect) day = prev(day);
  var count = 0;
  while (dayCompletion(all, day).isPerfect) {
    count++;
    day = prev(day);
  }
  return count;
}

/// La racha global más larga de toda la historia, hasta [today].
int bestGlobalStreak(Iterable<HabitStats> stats, DateTime today) {
  final all = stats.toList();
  var best = 0;
  var run = 0;
  for (
    var day = firstTrackedDay(all, today);
    !day.isAfter(today);
    day = DateTime(day.year, day.month, day.day + 1)
  ) {
    run = dayCompletion(all, day).isPerfect ? run + 1 : 0;
    if (run > best) best = run;
  }
  return best;
}

/// Avance 0.0 – 1.0 de los últimos [count] días terminando en [until], del
/// más viejo al más nuevo. Para un semanal es el avance respecto a su meta
/// repartida por día (en Sí/No semanal, un día marcado es 1).
List<double> recentDays(HabitStats s, DateTime until, {int count = 5}) => [
  for (var i = count - 1; i >= 0; i--)
    (s.valueOn(DateTime(until.year, until.month, until.day - i)) /
            s.dailyTarget)
        .clamp(0.0, 1.0),
];

/// Primer día con algo que mostrar: el hábito o registro más viejo.
DateTime firstTrackedDay(Iterable<HabitStats> stats, DateTime today) {
  var first = today;
  for (final s in stats) {
    if (s.createdOn.isBefore(first)) first = s.createdOn;
    for (final key in s.logs.keys) {
      final day = parseDayKey(key);
      if (day.isBefore(first)) first = day;
    }
  }
  return first;
}
