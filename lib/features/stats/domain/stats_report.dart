import '../../../shared/utils/day_key.dart';
import '../../habits/data/tables.dart';
import '../../habits/domain/day_completion.dart';
import '../../habits/domain/habit_progress.dart';
import '../../habits/domain/habit_stats.dart';

DateTime _addDays(DateTime d, int days) =>
    DateTime(d.year, d.month, d.day + days);

/// Días de calendario inclusivos, a medianoche local.
class DateRange {
  final DateTime from;
  final DateTime to;

  const DateRange(this.from, this.to);

  /// En UTC para que un cambio de horario no mueva la cuenta.
  int get days =>
      DateTime.utc(
        to.year,
        to.month,
        to.day,
      ).difference(DateTime.utc(from.year, from.month, from.day)).inDays +
      1;

  bool contains(DateTime day) => !day.isBefore(from) && !day.isAfter(to);

  /// Los mismos días, justo antes.
  DateRange get previous =>
      DateRange(_addDays(from, -days), _addDays(from, -1));

  @override
  bool operator ==(Object other) =>
      other is DateRange && other.from == from && other.to == to;

  @override
  int get hashCode => Object.hash(from, to);

  @override
  String toString() => 'DateRange(${dayKey(from)} – ${dayKey(to)})';
}

enum StatsPeriod {
  week,
  month,
  quarter,
  year;

  /// Rango que termina en [today]. Salvo el año, son semanas exactas (1, 4 y
  /// 13), así cada día de la semana pesa lo mismo.
  DateRange rangeAt(DateTime today) => DateRange(switch (this) {
    StatsPeriod.week => _addDays(today, -6),
    StatsPeriod.month => _addDays(today, -27),
    StatsPeriod.quarter => _addDays(today, -90),
    StatsPeriod.year => DateTime(today.year),
  }, today);
}

/// Un hábito con lo que necesitan las estadísticas.
class StatsHabit {
  final HabitStats stats;

  /// Día en que se archivó; null si sigue activo.
  final DateTime? archivedOn;

  /// "yyyy-MM-dd" -> cuándo se cumplió la meta de ese día.
  final Map<String, DateTime> completedAt;

  const StatsHabit(this.stats, {this.archivedOn, this.completedAt = const {}});

  bool get isActive => archivedOn == null;
}

/// Día en que se archivó un hábito. Los archivados antes de guardar la fecha
/// se dan por archivados el último día con progreso (o al crearse, si nunca
/// tuvieron: así no suman nada).
DateTime? archivedDay({
  required bool archived,
  required DateTime? archivedAt,
  required DateTime createdAt,
  required DayValues logs,
}) {
  if (!archived) return null;
  if (archivedAt != null) {
    return DateTime(archivedAt.year, archivedAt.month, archivedAt.day);
  }
  String? last;
  for (final e in logs.entries) {
    if (e.value > 0 && (last == null || e.key.compareTo(last) > 0)) {
      last = e.key;
    }
  }
  return last == null
      ? DateTime(createdAt.year, createdAt.month, createdAt.day)
      : parseDayKey(last);
}

/// Una oportunidad de cumplir: un día (diarios) o una semana (semanales; la
/// fecha es su lunes).
typedef Opportunity = ({DateTime date, bool done});

/// Oportunidades de [h] dentro de [range].
///
/// Lo que quedó a medias solo cuenta si ya se cumplió, para no penalizar algo
/// que no tuvo todo su tiempo: hoy, la semana en curso, la semana en que se
/// creó el hábito y el día (o semana) en que se archivó.
///
/// Una semana pertenece al rango donde cae su domingo, así nunca se cuenta en
/// dos periodos.
Iterable<Opportunity> opportunitiesOf(StatsHabit h, DateRange range) =>
    h.stats.period == HabitPeriod.weekly ? _weeks(h, range) : _days(h, range);

Iterable<Opportunity> _days(StatsHabit h, DateRange range) sync* {
  final s = h.stats;
  final archived = h.archivedOn;
  var end = range.to.isAfter(s.today) ? s.today : range.to;
  if (archived != null && archived.isBefore(end)) end = archived;
  var day = s.createdOn.isAfter(range.from) ? s.createdOn : range.from;
  for (; !day.isAfter(end); day = _addDays(day, 1)) {
    final done = s.isPeriodCompleted(day);
    if (!done && (day == s.today || day == archived)) continue;
    yield (date: day, done: done);
  }
}

Iterable<Opportunity> _weeks(StatsHabit h, DateRange range) sync* {
  final s = h.stats;
  final archived = h.archivedOn;
  for (
    var monday = weekStart(range.from);
    !monday.isAfter(range.to);
    monday = _addDays(monday, 7)
  ) {
    final sunday = _addDays(monday, 6);
    if (sunday.isBefore(s.createdOn)) continue;
    if (archived != null && archived.isBefore(monday)) continue;

    final ended = sunday.isBefore(s.today);
    if (!range.contains(ended ? sunday : s.today)) continue;

    final whole =
        ended &&
        !s.createdOn.isAfter(monday) &&
        (archived == null || archived.isAfter(sunday));
    final done = s.isPeriodCompleted(monday);
    if (done || whole) yield (date: monday, done: done);
  }
}

/// Cumplidas de un total de oportunidades.
class Completion {
  final int done;
  final int total;

  const Completion(this.done, this.total);

  factory Completion.of(Iterable<Opportunity> items) {
    var done = 0;
    var total = 0;
    for (final o in items) {
      total++;
      if (o.done) done++;
    }
    return Completion(done, total);
  }

  int get missed => total - done;

  /// 0–1, o null si no hubo ninguna oportunidad.
  double? get fraction => total == 0 ? null : done / total;

  int? get percent => total == 0 ? null : (done * 100 / total).round();

  @override
  bool operator ==(Object other) =>
      other is Completion && other.done == done && other.total == total;

  @override
  int get hashCode => Object.hash(done, total);

  @override
  String toString() => 'Completion($done/$total)';
}

/// Cumplimiento por día de la semana (solo hábitos diarios).
class WeekdayPattern {
  /// Lunes (0) a domingo (6).
  final List<Completion> days;

  const WeekdayPattern(this.days);

  bool get hasData => days.any((d) => d.total > 0);

  Iterable<double> get _fractions => days.map((d) => d.fraction).nonNulls;

  /// Con un solo día, o todos iguales, no hay mejor ni peor.
  bool get _differs => _fractions.toSet().length > 1;

  List<int> _where(double target) => [
    for (var i = 0; i < 7; i++)
      if (days[i].fraction == target) i,
  ];

  /// Los días con el % más alto (varios si empatan).
  List<int> get best =>
      _differs ? _where(_fractions.reduce((a, b) => a > b ? a : b)) : const [];

  /// El día con el % más bajo. Si empatan, el que acumula más fallos.
  int? get hardest {
    if (!_differs) return null;
    final worst = _where(_fractions.reduce((a, b) => a < b ? a : b));
    return worst.reduce((a, b) => days[b].missed > days[a].missed ? b : a);
  }
}

/// Franjas de 6 horas: 0–6, 6–12, 12–18 y 18–24.
enum DaySlot { night, morning, afternoon, evening }

/// Registros con hora que hacen falta para hablar de un patrón.
const int minTimedLogs = 10;

/// A qué hora se cumplen los hábitos.
class TimePattern {
  final Map<DaySlot, int> counts;

  /// Hora (0–23) con más registros; si empatan, la más temprana.
  final int peakHour;

  const TimePattern({required this.counts, required this.peakHour});

  int get total => counts.values.fold(0, (a, b) => a + b);

  /// null = sin datos suficientes (menos de [minTimedLogs]).
  static TimePattern? of(Iterable<DateTime> times) {
    final hours = List.filled(24, 0);
    var total = 0;
    for (final t in times) {
      hours[t.hour]++;
      total++;
    }
    if (total < minTimedLogs) return null;

    var peak = 0;
    for (var h = 1; h < 24; h++) {
      if (hours[h] > hours[peak]) peak = h;
    }
    return TimePattern(
      peakHour: peak,
      counts: {
        for (final slot in DaySlot.values)
          slot: hours
              .skip(slot.index * 6)
              .take(6)
              .fold(0, (int a, int b) => a + b),
      },
    );
  }
}

/// Horas de cumplimiento de [h] en [range]. Se descartan los días que se
/// marcaron después (hoy por ayer): esa hora es la del registro, no la de
/// cuándo se hizo.
Iterable<DateTime> completionTimes(StatsHabit h, DateRange range) sync* {
  for (final e in h.completedAt.entries) {
    if (dayKey(e.value) == e.key && range.contains(parseDayKey(e.key))) {
      yield e.value;
    }
  }
}

/// Todo lo que muestra la pestaña Estadísticas para un rango y un filtro.
class StatsReport {
  final Completion current;

  /// El periodo anterior de igual duración.
  final Completion previous;

  final HabitStreaks streaks;
  final WeekdayPattern weekdays;

  /// null = sin datos suficientes.
  final TimePattern? times;

  const StatsReport({
    required this.current,
    required this.previous,
    required this.streaks,
    required this.weekdays,
    required this.times,
  });

  /// Puntos porcentuales contra el periodo anterior. null si alguno de los
  /// dos no tiene datos.
  int? get delta {
    final now = current.percent;
    final before = previous.percent;
    return now == null || before == null ? null : now - before;
  }

  /// Cuánto falta para igualar la mejor racha.
  int get streakLeft => streaks.best - streaks.current;

  /// [habits] son los que pasan el filtro: uno, o todos (con archivados).
  factory StatsReport.of(
    List<StatsHabit> habits,
    DateRange range,
    DateTime today, {
    required bool single,
  }) {
    Iterable<Opportunity> all(DateRange r) =>
        habits.expand((h) => opportunitiesOf(h, r));

    final byWeekday = List.generate(7, (_) => <Opportunity>[]);
    for (final h in habits) {
      if (h.stats.period != HabitPeriod.daily) continue;
      for (final o in opportunitiesOf(h, range)) {
        byWeekday[o.date.weekday - 1].add(o);
      }
    }

    final HabitStreaks streaks;
    if (single) {
      streaks = habits.isEmpty ? HabitStreaks.zero : habits.first.stats.streaks;
    } else {
      // Solo activos, igual que el 🔥 de la pantalla principal.
      final active = habits.where((h) => h.isActive).map((h) => h.stats);
      streaks = HabitStreaks(
        current: globalStreak(active, today),
        best: bestGlobalStreak(active, today),
      );
    }

    return StatsReport(
      current: Completion.of(all(range)),
      previous: Completion.of(all(range.previous)),
      streaks: streaks,
      weekdays: WeekdayPattern([for (final d in byWeekday) Completion.of(d)]),
      times: TimePattern.of(habits.expand((h) => completionTimes(h, range))),
    );
  }
}
