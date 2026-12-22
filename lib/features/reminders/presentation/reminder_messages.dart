import '../../../l10n/app_localizations.dart';
import '../../habits/data/tables.dart';
import '../../habits/domain/format_minutes.dart';
import '../../habits/domain/reminder_times.dart';
import '../../habits/presentation/habit_style.dart';
import '../domain/reminder_plan.dart';

/// Título y cuerpo de un recordatorio.
typedef ReminderText = ({String title, String body});

/// Si el hábito tiene mensaje propio, ese es el cuerpo. Si no:
/// "💧 Agua" + cuerpo según tipo y periodo, con el progreso que tendrá el
/// hábito cuando suene. Ejemplos (es):
/// - count diario:    "¿Ya completaste tus 8 vasos? Llevas 3."
/// - duration diario: "Te faltan 45m para tu meta de hoy."
/// - check semanal:   "¿Ya lo hiciste hoy? 1 / 3 días esta semana"
ReminderText reminderText(AppLocalizations l, PlannedReminder r) {
  final habit = r.habit;
  final p = r.progress;
  final unit = habit.unit?.trim() ?? '';
  final weekly = habit.period == HabitPeriod.weekly;

  final custom = normalizeReminderMessage(habit.reminderMessage);
  final generic = switch (habit.type) {
    HabitType.check when weekly => l.reminderCheckWeekly(
      l.habitDaysProgress(p.value, p.target),
    ),
    HabitType.check => l.reminderCheckDaily,
    HabitType.count when weekly => l.reminderWeeklyProgress(
      unit.isEmpty
          ? l.habitProgressValue(p.value, p.target)
          : l.habitProgressValueUnit(p.value, p.target, unit),
    ),
    HabitType.count =>
      unit.isEmpty
          ? l.reminderCount(p.value, p.target)
          : l.reminderCountUnit(p.target, unit, p.value),
    HabitType.duration when weekly => l.reminderDurationLeftWeek(
      formatMinutes(p.target - p.value),
    ),
    HabitType.duration => l.reminderDurationLeft(
      formatMinutes(p.target - p.value),
    ),
  };
  return (
    title: '${habitEmojiFor(habit.icon)} ${habit.name}',
    body: custom ?? generic,
  );
}
