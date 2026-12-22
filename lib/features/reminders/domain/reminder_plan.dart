import '../../../core/database/app_database.dart';
import '../../habits/data/tables.dart';
import '../../habits/domain/habit_progress.dart';
import '../../habits/domain/reminder_times.dart';

/// iOS solo guarda 64 notificaciones pendientes por app.
const int maxPendingReminders = 64;

/// Solo se programa lo que cae en las próximas 48 h. Se vuelve a calcular
/// al abrir la app, al cambiar de día y con cada cambio de datos.
const Duration reminderWindow = Duration(hours: 48);

/// Un recordatorio concreto: un hábito a una fecha/hora, con el progreso que
/// tendrá en ese momento según lo que se sabe ahora.
class PlannedReminder {
  final Habit habit;

  /// Fecha y hora local en que debe sonar.
  final DateTime at;

  /// Progreso del periodo (día o semana) al que pertenece [at].
  final HabitProgress progress;

  const PlannedReminder({
    required this.habit,
    required this.at,
    required this.progress,
  });

  @override
  String toString() => 'PlannedReminder(${habit.name} @ $at)';
}

bool _sameDay(DateTime a, DateTime b) =>
    a.year == b.year && a.month == b.month && a.day == b.day;

/// Qué recordatorios programar a partir de [now]:
///
/// - Solo hábitos no archivados con el recordatorio activo y al menos una
///   hora. Los semanales también suenan diario.
/// - Solo horas futuras dentro de [reminderWindow].
/// - Si el periodo ya está cumplido, no se molesta: un diario cumplido hoy
///   no suena hoy (mañana sí); un semanal cumplido no suena el resto de la
///   semana. Un Sí/No semanal ya marcado hoy tampoco suena hoy.
/// - Ordenados por hora y recortados a [maxPendingReminders] (los más
///   cercanos primero).
///
/// [todayValues] y [weekValues] son habitId -> valor de hoy / de la semana
/// actual (lunes a domingo).
List<PlannedReminder> planReminders({
  required List<Habit> habits,
  required Map<int, int> todayValues,
  required Map<int, int> weekValues,
  required DateTime now,
  int limit = maxPendingReminders,
}) {
  final end = now.add(reminderWindow);
  final thisWeek = weekStart(now);
  final planned = <PlannedReminder>[];

  for (final habit in habits) {
    if (habit.archived || !habit.reminderEnabled) continue;
    final times = decodeReminderTimes(habit.reminderTimes);
    if (times.isEmpty) continue;

    // Hoy, mañana y pasado: con 48 h nunca hace falta más.
    for (var offset = 0; offset <= 2; offset++) {
      final day = DateTime(now.year, now.month, now.day + offset);
      final isToday = offset == 0;
      final sameWeek = weekStart(day) == thisWeek;

      final progress = HabitProgress.of(
        type: habit.type,
        period: habit.period,
        target: habit.target,
        todayValue: isToday ? (todayValues[habit.id] ?? 0) : 0,
        weekValue: sameWeek ? (weekValues[habit.id] ?? 0) : 0,
      );
      if (progress.isCompleted) continue;
      if (isToday &&
          habit.type == HabitType.check &&
          habit.period == HabitPeriod.weekly &&
          progress.doneToday) {
        continue;
      }

      for (final t in times) {
        final at = DateTime(day.year, day.month, day.day, t.hour, t.minute);
        // DateTime(..., 2:30) en un día de cambio de horario puede caer en
        // otro día; se descarta para no duplicar.
        if (!_sameDay(at, day)) continue;
        if (!at.isAfter(now) || at.isAfter(end)) continue;
        planned.add(PlannedReminder(habit: habit, at: at, progress: progress));
      }
    }
  }

  planned.sort((a, b) {
    final byTime = a.at.compareTo(b.at);
    if (byTime != 0) return byTime;
    final byOrder = a.habit.sortOrder.compareTo(b.habit.sortOrder);
    return byOrder != 0 ? byOrder : a.habit.id.compareTo(b.habit.id);
  });
  return planned.length > limit ? planned.sublist(0, limit) : planned;
}
