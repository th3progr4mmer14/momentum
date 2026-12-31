import 'dart:math' as math;

import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/material.dart';

import '../../../../core/database/app_database.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_tokens.dart';
import '../../../../l10n/l10n_x.dart';
import '../../../../shared/widgets/animated_check.dart';
import '../../../../shared/widgets/progress_ring.dart';
import '../../../challenges/domain/challenge_progress.dart';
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

/// Progreso corto, sin frecuencia: "3/8 vasos", "1/3 días", "15m/45m", "Hecho".
String habitCompactProgress(
  AppLocalizations l,
  Habit habit,
  HabitProgress progress,
) {
  final unit = habit.unit?.trim() ?? '';
  final value = progress.value;
  final target = progress.target;
  return switch (habit.type) {
    HabitType.check when habit.period == HabitPeriod.weekly =>
      l.habitCompactDays(value, target),
    HabitType.check => progress.isCompleted ? l.habitDone : l.habitPending,
    HabitType.count =>
      unit.isEmpty
          ? l.habitCompactValue('$value', '$target')
          : l.habitCompactUnit(value, target, unit),
    HabitType.duration => l.habitCompactValue(
      formatMinutes(value),
      formatMinutes(target),
    ),
  };
}

/// Subtítulo de la card: "Diario · 3/8 vasos", "Semanal · 1/3 días".
String habitCardSubtitle(
  AppLocalizations l,
  Habit habit,
  HabitProgress progress,
) => l.habitCardSubtitle(
  habit.period == HabitPeriod.weekly ? l.habitPeriodWeekly : l.habitPeriodDaily,
  habitCompactProgress(l, habit, progress),
);

/// Colores de una card según qué tan encendida está (0 = pendiente,
/// 1 = cumplida). Cumplida es el color sólido con tinta encima.
class _CardColors {
  final Color base;
  final Color charge;
  final Color text;
  final Color soft;
  final Color accent;
  final Color onAccent;
  final Color track;

  /// Días sin cumplir y palomita apagada: siempre 3:1 contra la card.
  final Color faint;

  const _CardColors({
    required this.base,
    required this.charge,
    required this.text,
    required this.soft,
    required this.accent,
    required this.onAccent,
    required this.track,
    required this.faint,
  });

  factory _CardColors.of(ColorScheme scheme, Color color, double lit) {
    Color over(double alpha) => Color.alphaBlend(
      color.withValues(alpha: alpha),
      scheme.surfaceContainerLow,
    );
    Color mix(Color a, Color b) => Color.lerp(a, b, lit)!;
    const ink = AppColors.ink;
    return _CardColors(
      base: mix(over(0.15), color),
      charge: mix(over(0.36), color),
      text: mix(scheme.onSurface, ink),
      soft: mix(
        scheme.onSurface.withValues(alpha: 0.8),
        ink.withValues(alpha: 0.86),
      ),
      accent: mix(color, ink),
      onAccent: mix(ink, color),
      faint: mix(
        visibleOn(over(0.15), scheme.onSurface),
        visibleOn(color, ink),
      ),
      track: mix(
        scheme.onSurface.withValues(alpha: 0.16),
        ink.withValues(alpha: 0.18),
      ),
    );
  }
}

/// Card de un hábito: ella misma es la barra de progreso. El color avanza de
/// izquierda a derecha y, al cumplir la meta, se enciende completa.
class HabitCard extends StatelessWidget {
  final Habit habit;
  final HabitProgress progress;
  final VoidCallback? onTap;

  /// Botón de la derecha: toggle (check), +1 (count) o +15 min (duration).
  /// En count / duration no hace nada si la meta ya está cumplida.
  final VoidCallback? onAction;

  /// Pulsación larga en el botón (count / duration): ajuste exacto.
  final VoidCallback? onActionLongPress;

  /// Botón ▶ de los hábitos de tiempo: abre el temporizador.
  final VoidCallback? onTimer;

  /// Racha actual; con 0 no se muestra.
  final int streak;

  /// Avance 0–1 de los últimos días, del más viejo al más nuevo.
  final List<double> recent;

  /// Reto en curso, si tiene.
  final ChallengeProgress? challenge;

  const HabitCard({
    super.key,
    required this.habit,
    required this.progress,
    this.onTap,
    this.onAction,
    this.onActionLongPress,
    this.onTimer,
    this.streak = 0,
    this.recent = const [],
    this.challenge,
  });

  @override
  Widget build(BuildContext context) {
    final duration = AppMotion.of(context, AppMotion.fill);
    return TweenAnimationBuilder<double>(
      tween: Tween(end: progress.isCompleted ? 1 : 0),
      duration: duration,
      curve: AppMotion.curve,
      builder: (context, lit, _) => _build(context, lit, duration),
    );
  }

  Widget _build(BuildContext context, double lit, Duration duration) {
    final l = context.l10n;
    final theme = Theme.of(context);
    final c = _CardColors.of(
      theme.colorScheme,
      habitColorFor(habit.color),
      lit,
    );
    final soft = theme.textTheme.bodySmall?.copyWith(
      color: c.soft,
      fontWeight: FontWeight.w500,
    );

    return ClipRRect(
      borderRadius: AppRadii.cardAll,
      child: ColoredBox(
        color: c.base,
        child: Stack(
          children: [
            Positioned.fill(
              child: TweenAnimationBuilder<double>(
                tween: Tween(end: progress.fraction),
                duration: duration,
                curve: AppMotion.curve,
                builder: (_, f, _) => FractionallySizedBox(
                  alignment: Alignment.centerLeft,
                  widthFactor: f,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: c.charge,
                      borderRadius: AppRadii.cardAll,
                    ),
                  ),
                ),
              ),
            ),
            Material(
              type: MaterialType.transparency,
              child: InkWell(
                onTap: onTap,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
                  child: Row(
                    children: [
                      _IconTile(
                        icon: habitIconFor(habit.icon),
                        completed: progress.isCompleted,
                        colors: c,
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Flexible(
                                  child: Text(
                                    habit.name,
                                    style: theme.textTheme.titleMedium
                                        ?.copyWith(color: c.text),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                                if (habit.reminderEnabled)
                                  _ReminderBell(habit: habit, color: c.soft),
                              ],
                            ),
                            Text(
                              habitCardSubtitle(l, habit, progress),
                              style: soft,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                            if (recent.isNotEmpty ||
                                streak > 0 ||
                                challenge != null) ...[
                              const SizedBox(height: 8),
                              Wrap(
                                spacing: 12,
                                runSpacing: 6,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                children: [
                                  if (recent.isNotEmpty)
                                    FittedBox(
                                      fit: BoxFit.scaleDown,
                                      child: _RecentDays(
                                        days: recent,
                                        colors: c,
                                      ),
                                    ),
                                  if (streak > 0)
                                    HabitStreakBadge(
                                      streak: streak,
                                      period: habit.period,
                                      style: theme.textTheme.labelMedium
                                          ?.copyWith(color: c.text),
                                    ),
                                  if (challenge case final p?)
                                    _ChallengeTag(progress: p, color: c.text),
                                ],
                              ),
                            ],
                          ],
                        ),
                      ),
                      const SizedBox(width: 10),
                      if (onTimer != null) ...[
                        IconButton(
                          tooltip: l.timerOpen,
                          constraints: const BoxConstraints.tightFor(
                            width: 44,
                            height: 44,
                          ),
                          style: IconButton.styleFrom(
                            backgroundColor: c.track,
                            foregroundColor: c.text,
                            shape: const CircleBorder(),
                          ),
                          onPressed: onTimer,
                          icon: const Icon(Icons.play_arrow_rounded, size: 28),
                        ),
                        const SizedBox(width: 8),
                      ],
                      _ActionButton(
                        habit: habit,
                        progress: progress,
                        colors: c,
                        onPressed: onAction,
                        onLongPress: onActionLongPress,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// "Reto 12/30" con su banderita.
class _ChallengeTag extends StatelessWidget {
  final ChallengeProgress progress;
  final Color color;

  const _ChallengeTag({required this.progress, required this.color});

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Icon(Icons.flag_rounded, size: 16, color: color),
      const SizedBox(width: 3),
      Flexible(
        child: Text(
          context.l10n.challengeTag(progress.current, progress.length),
          style: Theme.of(
            context,
          ).textTheme.labelMedium?.copyWith(color: color),
        ),
      ),
    ],
  );
}

/// Campanita junto al nombre si el hábito tiene recordatorios.
class _ReminderBell extends StatelessWidget {
  final Habit habit;
  final Color color;

  const _ReminderBell({required this.habit, required this.color});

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
        excludeFromSemantics: true,
        child: Icon(
          Icons.notifications_rounded,
          size: 16,
          semanticLabel: label,
          color: color,
        ),
      ),
    );
  }
}

/// Icono del hábito; al cumplir se invierte y le sale una palomita.
class _IconTile extends StatelessWidget {
  final IconData icon;
  final bool completed;
  final _CardColors colors;

  const _IconTile({
    required this.icon,
    required this.completed,
    required this.colors,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox.square(
      dimension: 50,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: colors.accent,
                borderRadius: AppRadii.tileAll,
              ),
              child: Icon(icon, size: 30, color: colors.onAccent),
            ),
          ),
          Positioned(
            right: -5,
            bottom: -5,
            child: AnimatedScale(
              scale: completed ? 1 : 0,
              duration: AppMotion.of(context, AppMotion.medium),
              curve: Curves.easeOutBack,
              child: Semantics(
                label: completed ? context.l10n.habitCompleted : null,
                child: Container(
                  width: 22,
                  height: 22,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: colors.base,
                    shape: BoxShape.circle,
                  ),
                  child: AnimatedCheck(
                    checked: completed,
                    size: 19,
                    strokeWidth: 3,
                    color: colors.text,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Los últimos días: palomita si se cumplió, anillo parcial si no.
class _RecentDays extends StatelessWidget {
  final List<double> days;
  final _CardColors colors;

  static const double _size = 17;
  static const double _gap = 5;

  const _RecentDays({required this.days, required this.colors});

  @override
  Widget build(BuildContext context) {
    final done = days.where((d) => d >= 1).length;
    return Semantics(
      label: context.l10n.habitRecentDays(done, days.length),
      child: CustomPaint(
        size: Size(days.length * (_size + _gap) - _gap, _size),
        painter: _RecentPainter(days, colors),
      ),
    );
  }
}

class _RecentPainter extends CustomPainter {
  final List<double> days;
  final _CardColors colors;

  _RecentPainter(this.days, this.colors);

  @override
  void paint(Canvas canvas, Size size) {
    const d = _RecentDays._size;
    for (final (i, f) in days.indexed) {
      final box = Rect.fromLTWH(i * (d + _RecentDays._gap), 0, d, d);
      if (f >= 1) {
        canvas.drawOval(box, Paint()..color = colors.accent);
        paintCheck(canvas, box.deflate(1.5), colors.onAccent, 2.2);
        continue;
      }
      final ring = box.deflate(1.25);
      final paint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5
        ..strokeCap = StrokeCap.round
        ..color = colors.faint;
      canvas.drawOval(ring, paint);
      if (f > 0) {
        canvas.drawArc(
          ring,
          -math.pi / 2,
          math.pi * 2 * f,
          false,
          paint..color = colors.accent,
        );
      }
    }
  }

  @override
  bool shouldRepaint(_RecentPainter old) =>
      !listEquals(old.days, days) ||
      old.colors.accent != colors.accent ||
      old.colors.faint != colors.faint;
}

class _ActionButton extends StatelessWidget {
  final Habit habit;
  final HabitProgress progress;
  final _CardColors colors;
  final VoidCallback? onPressed;
  final VoidCallback? onLongPress;

  const _ActionButton({
    required this.habit,
    required this.progress,
    required this.colors,
    this.onPressed,
    this.onLongPress,
  });

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final isCheck = habit.type == HabitType.check;
    // Contador / tiempo: con la meta cumplida es una palomita y el toque ya no
    // suma (para no pasarse sin querer); el ajuste sigue en la pulsación larga.
    final locked = !isCheck && progress.isCompleted;
    final checked = isCheck ? progress.doneToday : locked;
    final step = habit.type == HabitType.count
        ? '+1'
        : '+${formatMinutes(habitDurationStep)}';
    final label = switch (habit.type) {
      _ when locked => l.habitCompleted,
      HabitType.check => checked ? l.habitMarkUndone : l.habitMarkDone,
      HabitType.count => l.habitAddOne,
      HabitType.duration => step,
    };

    return Semantics(
      // Nodo propio: sin onTap se fundiría con el de la card.
      container: true,
      button: true,
      label: label,
      excludeSemantics: true,
      onTap: locked ? null : onPressed,
      onLongPress: onLongPress,
      child: InkResponse(
        // Vacío y no null: con null el toque abriría el hábito (la card).
        onTap: locked ? () {} : onPressed,
        onLongPress: onLongPress,
        radius: 34,
        child: ProgressRing(
          size: 56,
          strokeWidth: 5,
          fraction: progress.fraction,
          color: colors.accent,
          trackColor: colors.track,
          child: AnimatedContainer(
            duration: AppMotion.of(context, AppMotion.medium),
            curve: AppMotion.curve,
            width: 40,
            height: 40,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: colors.accent.withValues(alpha: checked ? 1 : 0),
              shape: BoxShape.circle,
            ),
            child: isCheck || locked
                ? Stack(
                    alignment: Alignment.center,
                    children: [
                      if (!checked)
                        CustomPaint(
                          size: const Size.square(26),
                          painter: _GhostCheckPainter(colors.faint),
                        ),
                      AnimatedCheck(
                        checked: checked,
                        size: 28,
                        color: colors.onAccent,
                      ),
                    ],
                  )
                : FittedBox(
                    child: Text(
                      step,
                      style: Theme.of(context).textTheme.labelLarge?.copyWith(
                        color: colors.text,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
          ),
        ),
      ),
    );
  }
}

class _GhostCheckPainter extends CustomPainter {
  final Color color;

  _GhostCheckPainter(this.color);

  @override
  void paint(Canvas canvas, Size size) =>
      paintCheck(canvas, Offset.zero & size, color, 3.5);

  @override
  bool shouldRepaint(_GhostCheckPainter old) => old.color != color;
}
