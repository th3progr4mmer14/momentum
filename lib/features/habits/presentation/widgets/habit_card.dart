import 'package:flutter/material.dart';

import '../../../../core/database/app_database.dart';
import '../../../../l10n/l10n_x.dart';
import '../../data/tables.dart';
import '../../domain/format_minutes.dart';
import '../../domain/habit_progress.dart';
import '../../domain/reminder_times.dart';
import '../habit_style.dart';
import 'habit_reminder_field.dart';
import 'habit_streak_badge.dart';

/// Minutos que suma el botón rápido de los hábitos de tiempo.
const int habitDurationStep = 15;

/// Texto de progreso: "Hecho", "3 / 8 vasos", "1h 15m / 2h",
/// "120 / 200 páginas esta semana", "2 / 3 días esta semana"...
String habitProgressLabel(
  AppLocalizations l,
  Habit habit,
  HabitProgress progress,
) {
  final unit = habit.unit?.trim() ?? '';
  final weekly = habit.period == HabitPeriod.weekly;
  final base = switch (habit.type) {
    HabitType.check when weekly => l.habitDaysProgress(
      progress.value,
      progress.target,
    ),
    HabitType.check => progress.isCompleted ? l.habitDone : l.habitPending,
    HabitType.count =>
      unit.isEmpty
          ? l.habitProgressValue(progress.value, progress.target)
          : l.habitProgressValueUnit(progress.value, progress.target, unit),
    // Siempre en minutos: una unidad guardada (de versiones viejas) se ignora.
    HabitType.duration => l.habitProgressText(
      formatMinutes(progress.value),
      formatMinutes(progress.target),
    ),
  };
  return weekly ? l.habitThisWeek(base) : base;
}

/// Card de un hábito. La usan la lista y la vista previa del formulario.
class HabitCard extends StatelessWidget {
  final Habit habit;
  final HabitProgress progress;
  final VoidCallback? onTap;

  /// Botón de la derecha: toggle (check), +1 (count) o +15 min (duration).
  final VoidCallback? onAction;

  /// Pulsación larga en el botón (count / duration): ajuste exacto.
  final VoidCallback? onActionLongPress;

  /// Racha actual; con 0 no se muestra.
  final int streak;

  const HabitCard({
    super.key,
    required this.habit,
    required this.progress,
    this.onTap,
    this.onAction,
    this.onActionLongPress,
    this.streak = 0,
  });

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final theme = Theme.of(context);
    final color = Color(habit.color);
    final done = progress.isCompleted;

    return Card(
      color: done
          ? Color.alphaBlend(
              color.withValues(alpha: 0.12),
              theme.cardTheme.color ?? theme.colorScheme.surfaceContainerLow,
            )
          : null,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: done
            ? BorderSide(color: color.withValues(alpha: 0.6), width: 1.5)
            : BorderSide.none,
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
          child: Row(
            children: [
              _ProgressIcon(
                icon: habitIconFor(habit.icon),
                color: color,
                fraction: progress.fraction,
                completed: done,
                completedLabel: l.habitCompleted,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            habit.name,
                            style: theme.textTheme.titleMedium,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        if (habit.reminderEnabled) _ReminderBell(habit: habit),
                        if (streak > 0) ...[
                          const SizedBox(width: 8),
                          HabitStreakBadge(
                            streak: streak,
                            period: habit.period,
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      habitProgressLabel(l, habit, progress),
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: done ? color : theme.colorScheme.outline,
                        fontWeight: done ? FontWeight.w600 : null,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              _ActionButton(
                habit: habit,
                progress: progress,
                color: color,
                onPressed: onAction,
                onLongPress: onActionLongPress,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Campanita junto al nombre si el hábito tiene recordatorios.
class _ReminderBell extends StatelessWidget {
  final Habit habit;

  const _ReminderBell({required this.habit});

  @override
  Widget build(BuildContext context) {
    final times = decodeReminderTimes(habit.reminderTimes);
    if (times.isEmpty) return const SizedBox.shrink();
    final label = context.l10n.habitReminderTooltip(
      times.map((t) => formatReminderTime(context, t)).join(', '),
    );
    return Padding(
      padding: const EdgeInsets.only(left: 6),
      child: Tooltip(
        message: label,
        child: Icon(
          Icons.notifications_active_outlined,
          size: 16,
          semanticLabel: label,
          color: Theme.of(context).colorScheme.outline,
        ),
      ),
    );
  }
}

/// Icono en un círculo de su color, rodeado por el anillo de progreso.
class _ProgressIcon extends StatelessWidget {
  final IconData icon;
  final Color color;
  final double fraction;
  final bool completed;
  final String completedLabel;

  const _ProgressIcon({
    required this.icon,
    required this.color,
    required this.fraction,
    required this.completed,
    required this.completedLabel,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox.square(
      dimension: 52,
      child: Stack(
        alignment: Alignment.center,
        children: [
          SizedBox.square(
            dimension: 52,
            child: TweenAnimationBuilder<double>(
              tween: Tween(end: fraction),
              duration: const Duration(milliseconds: 350),
              curve: Curves.easeOutCubic,
              builder: (_, value, _) => CircularProgressIndicator(
                value: value,
                strokeWidth: 4,
                strokeCap: StrokeCap.round,
                color: color,
                backgroundColor: color.withValues(alpha: 0.18),
              ),
            ),
          ),
          CircleAvatar(
            radius: 19,
            backgroundColor: completed ? color : color.withValues(alpha: 0.18),
            child: Icon(
              icon,
              size: 22,
              color: completed ? Colors.white : color,
            ),
          ),
          if (completed)
            Positioned(
              right: 0,
              bottom: 0,
              child: Tooltip(
                message: completedLabel,
                child: CircleAvatar(
                  radius: 9,
                  backgroundColor: Theme.of(context).colorScheme.surface,
                  child: Icon(Icons.check_circle, size: 18, color: color),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _ActionButton extends StatelessWidget {
  final Habit habit;
  final HabitProgress progress;
  final Color color;
  final VoidCallback? onPressed;
  final VoidCallback? onLongPress;

  const _ActionButton({
    required this.habit,
    required this.progress,
    required this.color,
    this.onPressed,
    this.onLongPress,
  });

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;

    if (habit.type == HabitType.check) {
      final checked = progress.doneToday;
      return IconButton(
        tooltip: checked ? l.habitMarkUndone : l.habitMarkDone,
        iconSize: 32,
        onPressed: onPressed,
        icon: Icon(
          checked ? Icons.check_circle : Icons.radio_button_unchecked,
          color: checked ? color : Theme.of(context).colorScheme.outline,
        ),
      );
    }

    final label = habit.type == HabitType.count
        ? '+1'
        : '+${formatMinutes(habitDurationStep)}';
    return Tooltip(
      message: habit.type == HabitType.count ? l.habitAddOne : label,
      child: FilledButton.tonal(
        onPressed: onPressed,
        onLongPress: onLongPress,
        style: FilledButton.styleFrom(
          backgroundColor: color.withValues(alpha: 0.18),
          foregroundColor: color,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          minimumSize: const Size(56, 40),
        ),
        child: Text(label, style: const TextStyle(fontWeight: FontWeight.w700)),
      ),
    );
  }
}
