import '../data/tables.dart';

/// Lunes de la semana de [date], a medianoche (semana lunes-domingo).
/// Se construye con DateTime(y, m, d) para no depender de horas (DST).
DateTime weekStart(DateTime date) =>
    DateTime(date.year, date.month, date.day - (date.weekday - 1));

/// Domingo de la semana de [date], a medianoche.
DateTime weekEnd(DateTime date) {
  final start = weekStart(date);
  return DateTime(start.year, start.month, start.day + 6);
}

/// Máximo de días por semana para un check semanal.
const int maxDaysPerWeek = 7;

/// Meta real según tipo y periodo:
/// - check diario: siempre 1.
/// - check semanal: días por semana (1–7); cada día marcado cuenta 1.
/// - count / duration: lo que diga [target] (mínimo 1; duration en minutos).
int effectiveTarget(HabitType type, HabitPeriod period, int target) {
  if (type == HabitType.check) {
    if (period == HabitPeriod.daily) return 1;
    return target.clamp(1, maxDaysPerWeek);
  }
  return target < 1 ? 1 : target;
}

/// Meta de UN día: la del hábito si es diario. Los semanales no tienen meta
/// diaria: en Sí/No es marcar el día, y en contador / tiempo, la parte que
/// toca por día (meta / 7, hacia arriba).
int dayGoal(HabitType type, HabitPeriod period, int target) {
  final goal = effectiveTarget(type, period, target);
  if (period == HabitPeriod.daily) return goal;
  return type == HabitType.check ? 1 : (goal / 7).ceil();
}

/// Progreso de un hábito en su periodo (hoy o la semana actual).
class HabitProgress {
  final HabitType type;
  final HabitPeriod period;

  /// Valor acumulado del periodo. Para check semanal = días marcados
  /// (cada día vale 0 o 1).
  final int value;

  /// Valor solo de hoy (lo que tocan los botones de la card).
  final int todayValue;

  final int target;

  HabitProgress({
    required this.type,
    required this.period,
    required this.value,
    required this.todayValue,
    required int target,
  }) : target = effectiveTarget(type, period, target);

  /// 0.0 – 1.0 (se topa en 1 aunque te pases de la meta).
  double get fraction {
    final f = value / target;
    return f > 1 ? 1 : (f < 0 ? 0 : f);
  }

  bool get isCompleted => value >= target;

  /// ¿Hoy está marcado? (solo tiene sentido para check).
  bool get doneToday => todayValue > 0;

  /// Cómo quedaría el progreso si hoy pasa a valer [newTodayValue].
  HabitProgress withToday(int newTodayValue) {
    final safe = newTodayValue < 0 ? 0 : newTodayValue;
    return HabitProgress(
      type: type,
      period: period,
      value: value - todayValue + safe,
      todayValue: safe,
      target: target,
    );
  }

  /// Arma el progreso a partir de los valores sumados por hábito.
  factory HabitProgress.of({
    required HabitType type,
    required HabitPeriod period,
    required int target,
    required int todayValue,
    required int weekValue,
  }) {
    return HabitProgress(
      type: type,
      period: period,
      value: period == HabitPeriod.weekly ? weekValue : todayValue,
      todayValue: todayValue,
      target: target,
    );
  }
}
