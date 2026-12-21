import '../../../shared/utils/day_key.dart';
import '../data/tables.dart';
import 'habit_progress.dart';

/// Logs de UN hábito: "yyyy-MM-dd" -> valor del día.
typedef DayValues = Map<String, int>;

/// Medianoche local de [d].
DateTime _dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

/// [d] + [days] días de calendario (sin sumar horas, para no pelear con DST).
DateTime _addDays(DateTime d, int days) =>
    DateTime(d.year, d.month, d.day + days);

/// Racha actual y mejor racha, en días (diarios) o semanas (semanales).
class HabitStreaks {
  final int current;
  final int best;

  const HabitStreaks({required this.current, required this.best});

  static const zero = HabitStreaks(current: 0, best: 0);

  @override
  bool operator ==(Object other) =>
      other is HabitStreaks && other.current == current && other.best == best;

  @override
  int get hashCode => Object.hash(current, best);

  @override
  String toString() => 'HabitStreaks(current: $current, best: $best)';
}

/// Estadísticas de un hábito calculadas en memoria a partir de sus logs.
class HabitStats {
  final HabitType type;
  final HabitPeriod period;

  /// Meta real (ya pasada por [effectiveTarget]).
  final int target;

  /// Día de creación (medianoche local).
  final DateTime createdOn;

  final DayValues logs;

  /// Hoy a medianoche.
  final DateTime today;

  HabitStats({
    required this.type,
    required this.period,
    required int target,
    required DateTime createdAt,
    required this.logs,
    required DateTime today,
  }) : target = effectiveTarget(type, period, target),
       createdOn = _dateOnly(createdAt),
       today = _dateOnly(today);

  bool get _weekly => period == HabitPeriod.weekly;

  /// Valor de un día. En Sí/No cada día cuenta como máximo 1.
  int valueOn(DateTime day) {
    final v = logs[dayKey(day)] ?? 0;
    if (v <= 0) return 0;
    return type == HabitType.check ? 1 : v;
  }

  int _weekValue(DateTime monday) {
    var sum = 0;
    for (var i = 0; i < 7; i++) {
      sum += valueOn(_addDays(monday, i));
    }
    return sum;
  }

  /// ¿Se cumplió el periodo (día o semana lun–dom) que contiene a [date]?
  bool isPeriodCompleted(DateTime date) =>
      _weekly ? _weekValue(weekStart(date)) >= target : valueOn(date) >= target;

  /// Inicio del periodo que contiene a [date].
  DateTime _periodStart(DateTime date) =>
      _weekly ? weekStart(date) : _dateOnly(date);

  DateTime _prevPeriod(DateTime start) => _addDays(start, _weekly ? -7 : -1);

  // ----------------------------------------------------------------- Rachas

  /// Periodos consecutivos cumplidos hasta hoy. Si el periodo en curso aún
  /// no se cumple, la racha no se rompe: se cuenta desde el anterior.
  int get currentStreak {
    var p = _periodStart(today);
    if (!isPeriodCompleted(p)) p = _prevPeriod(p);
    var count = 0;
    while (isPeriodCompleted(p)) {
      count++;
      p = _prevPeriod(p);
    }
    return count;
  }

  /// La racha más larga de toda la historia (hasta hoy).
  int get bestStreak {
    // Periodos con algún registro, sin repetir y en orden.
    final starts = <DateTime>{};
    for (final entry in logs.entries) {
      if (entry.value <= 0) continue;
      final day = parseDayKey(entry.key);
      if (day.isAfter(today)) continue;
      starts.add(_periodStart(day));
    }
    final sorted = starts.where(isPeriodCompleted).toList()..sort();

    var best = 0;
    var run = 0;
    DateTime? prev;
    for (final p in sorted) {
      run = (prev != null && _prevPeriod(p) == prev) ? run + 1 : 1;
      if (run > best) best = run;
      prev = p;
    }
    return best;
  }

  HabitStreaks get streaks =>
      HabitStreaks(current: currentStreak, best: bestStreak);

  // ------------------------------------------------------- Cumplimiento año

  /// Periodos cumplidos / periodos transcurridos de [year], contando desde
  /// max(creación, 1 de enero) hasta min(hoy, 31 de diciembre).
  ///
  /// El periodo en curso solo cuenta si ya se cumplió (igual que la racha:
  /// que hoy aún no esté hecho no debe bajar el %). Una semana cuenta en el
  /// año si alguno de sus días cae dentro del rango.
  ///
  /// Devuelve null si aún no ha transcurrido ningún periodo.
  double? yearCompletion(int year) {
    final jan1 = DateTime(year);
    final dec31 = DateTime(year, 12, 31);
    final from = createdOn.isAfter(jan1) ? createdOn : jan1;
    final to = today.isBefore(dec31) ? today : dec31;
    if (from.isAfter(to)) return null;

    final current = _periodStart(today);
    var elapsed = 0;
    var done = 0;
    for (var p = _periodStart(from); !p.isAfter(to); p = _nextPeriod(p)) {
      final completed = isPeriodCompleted(p);
      if (p == current && !completed) continue; // en curso y sin cumplir
      elapsed++;
      if (completed) done++;
    }
    return elapsed == 0 ? null : done / elapsed;
  }

  DateTime _nextPeriod(DateTime start) => _addDays(start, _weekly ? 7 : 1);

  // ----------------------------------------------------------------- Heatmap

  /// Cuánto tiene que sumar un día para contar como 100% en el heatmap.
  /// Semanales: meta / 7 (en Sí/No semanal, un día marcado ya es el máximo).
  double get dailyTarget {
    if (!_weekly) return target.toDouble();
    if (type == HabitType.check) return 1;
    return target / 7;
  }

  /// Nivel 0–4 de un día (0, 25, 50, 75, 100%).
  int levelOn(DateTime day) => heatLevel(valueOn(day), dailyTarget);

  /// Niveles de todos los días de [year] que tengan progreso (> 0).
  /// Los días que no aparecen son nivel 0.
  Map<String, int> levelsForYear(int year) {
    final prefix = '$year-';
    return {
      for (final entry in logs.entries)
        if (entry.key.startsWith(prefix) && entry.value > 0)
          entry.key: levelOn(parseDayKey(entry.key)),
    };
  }
}

/// Niveles del heatmap: 0 = nada, 4 = meta del día cumplida.
const int heatLevels = 4;

/// min(value / dailyTarget, 1) llevado a 5 niveles (0, 25, 50, 75, 100%).
/// Cualquier progreso > 0 es al menos nivel 1, y solo la meta completa
/// llega a 4 (99% se queda en 3).
int heatLevel(int value, double dailyTarget) {
  if (value <= 0) return 0;
  if (dailyTarget <= 0) return heatLevels;
  final f = value / dailyTarget;
  if (f >= 1) return heatLevels;
  final level = (f * heatLevels).floor();
  return level < 1 ? 1 : level;
}
