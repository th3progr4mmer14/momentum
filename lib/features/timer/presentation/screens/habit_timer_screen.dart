import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/database/app_database.dart';
import '../../../../core/router/app_routes.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_tokens.dart';
import '../../../../l10n/l10n_x.dart';
import '../../../../shared/utils/day_key.dart';
import '../../../../shared/widgets/animated_check.dart';
import '../../../../shared/widgets/content_width.dart';
import '../../../../shared/widgets/empty_state.dart';
import '../../../../shared/widgets/icon_badge.dart';
import '../../../../shared/widgets/pill_selector.dart';
import '../../../../shared/widgets/progress_ring.dart';
import '../../../habits/data/tables.dart';
import '../../../habits/domain/format_minutes.dart';
import '../../../habits/domain/habit_progress.dart';
import '../../../habits/domain/habit_stats.dart';
import '../../../habits/presentation/day_label.dart';
import '../../../habits/presentation/habit_style.dart';
import '../../../habits/presentation/providers/habit_stats_providers.dart';
import '../../../habits/presentation/providers/habits_controller.dart';
import '../../../reminders/presentation/providers/reminder_providers.dart';
import '../../domain/habit_timer.dart';
import '../providers/timer_providers.dart';
import '../widgets/ticking.dart';

enum _Exit { log, keep, discard }

/// Lo registrado en el periodo (día o semana) de [day].
int _periodValue(HabitStats stats, DateTime day) {
  if (stats.period == HabitPeriod.daily) return stats.valueOn(day);
  final monday = weekStart(day);
  return [
    for (var i = 0; i < 7; i++)
      stats.valueOn(DateTime(monday.year, monday.month, monday.day + i)),
  ].fold(0, (a, b) => a + b);
}

/// Lo que falta para la meta de [day]; 15 min si ya está cumplida.
Duration suggestedCountdown(HabitStats stats, DateTime day) {
  final target = effectiveTarget(stats.type, stats.period, stats.target);
  final left =
      dayGoal(stats.type, stats.period, stats.target) - stats.valueOn(day);
  if (left <= 0 || _periodValue(stats, day) >= target) return defaultCountdown;
  final duration = Duration(minutes: left);
  return duration > maxCountdown ? maxCountdown : duration;
}

/// Temporizador de un hábito de tiempo.
class HabitTimerScreen extends ConsumerStatefulWidget {
  final int habitId;

  const HabitTimerScreen({super.key, required this.habitId});

  @override
  ConsumerState<HabitTimerScreen> createState() => _HabitTimerScreenState();
}

class _HabitTimerScreenState extends ConsumerState<HabitTimerScreen> {
  TimerMode _mode = TimerMode.countdown;

  /// Duración elegida con ±5 antes de iniciar; null = la sugerida.
  Duration? _picked;

  late final TimerScreenPresence _presence;
  late final Future<void> Function(bool on) _wakelock;
  bool _awake = false;

  HabitTimerController get _controller => ref.read(habitTimerProvider.notifier);

  @override
  void initState() {
    super.initState();
    _presence = ref.read(timerScreenPresenceProvider)..habitId = widget.habitId;
    _wakelock = ref.read(wakelockProvider);
  }

  @override
  void dispose() {
    if (_presence.habitId == widget.habitId) _presence.habitId = null;
    if (_awake) _wakelock(false);
    super.dispose();
  }

  void _keepAwake(bool on) {
    if (on == _awake) return;
    _awake = on;
    _wakelock(on);
  }

  void _close() {
    if (context.canPop()) {
      context.pop();
    } else {
      context.go(AppRoutes.habits);
    }
  }

  Future<void> _start(Habit habit, DateTime day, Duration duration) async {
    final other = ref.read(habitTimerProvider);
    if (other != null) {
      final l = context.l10n;
      final replace = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(l.timerBusyTitle),
          content: Text(l.timerBusyMessage(other.habitName)),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: Text(l.timerBusyOpen),
            ),
            FilledButton(
              onPressed: () => Navigator.of(ctx).pop(true),
              child: Text(l.timerBusyReplace),
            ),
          ],
        ),
      );
      if (replace == null || !mounted) return;
      if (!replace) {
        context.pushReplacement(AppRoutes.habitTimer(other.habitId));
        return;
      }
      await _controller.finish();
      if (!mounted) return;
    }
    unawaited(HapticFeedback.lightImpact());
    await _controller.start(
      habit: habit,
      day: day,
      mode: _mode,
      duration: duration,
    );
  }

  Future<void> _confirmExit() async {
    final l = context.l10n;
    final timer = ref.read(habitTimerProvider);
    if (timer == null) return _close();
    final minutes = loggedMinutes(
      timer.elapsed(ref.read(timerClockProvider)()),
    );
    final choice = await showDialog<_Exit>(
      context: context,
      builder: (ctx) {
        void pick(_Exit e) => Navigator.of(ctx).pop(e);
        return AlertDialog(
          title: Text(l.timerExitTitle),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(l.timerExitMessage),
              const SizedBox(height: 20),
              FilledButton(
                onPressed: () => pick(_Exit.keep),
                child: Text(l.timerExitKeep),
              ),
              if (minutes > 0) ...[
                const SizedBox(height: 8),
                FilledButton.tonal(
                  onPressed: () => pick(_Exit.log),
                  child: Text(l.timerExitLog(formatMinutes(minutes))),
                ),
              ],
              const SizedBox(height: 8),
              TextButton(
                onPressed: () => pick(_Exit.discard),
                child: Text(l.timerExitDiscard),
              ),
            ],
          ),
        );
      },
    );
    // Si terminó mientras decidía, se queda a ver el resumen.
    if (!mounted || choice == null) return;
    if (ref.read(habitTimerProvider) == null) return;
    switch (choice) {
      case _Exit.keep:
        break;
      case _Exit.discard:
        _controller.discard();
      case _Exit.log:
        // Ya no se verá aquí: que salga como aviso en la lista.
        _presence.habitId = null;
        await _controller.finish();
        if (!mounted) return;
    }
    _close();
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final habits = ref.watch(activeHabitsProvider);
    final stats = ref.watch(habitStatsMapProvider)[widget.habitId];
    final logs = ref.watch(habitLogsProvider);
    final habit = habits.value
        ?.where((h) => h.id == widget.habitId && h.type == HabitType.duration)
        .firstOrNull;

    final active = ref.watch(habitTimerProvider);
    final timer = active?.habitId == widget.habitId ? active : null;
    final running = timer?.isRunning ?? false;
    _keepAwake(running);

    final latest = ref.watch(timerResultProvider);
    final result = timer == null && latest?.habitId == widget.habitId
        ? latest
        : null;

    final Widget body;
    if (habit != null && result != null) {
      body = _Summary(habit: habit, result: result, onDone: _close);
    } else if (habit != null && stats != null && logs.hasValue) {
      body = _timer(habit, stats, timer);
    } else if (habits.hasValue && habit == null) {
      body = EmptyState(icon: Icons.timer_off_rounded, title: l.errorGeneric);
    } else {
      body = const Center(child: CircularProgressIndicator());
    }

    return PopScope(
      canPop: !running,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) {
          // Ya se vio el resumen (si se salió con "Registrar", falta el aviso).
          if (_presence.habitId != widget.habitId) return;
          final results = ref.read(timerResultProvider.notifier);
          Future.microtask(results.clear);
        } else {
          _confirmExit();
        }
      },
      child: Scaffold(
        appBar: AppBar(title: Text(l.timerTitle)),
        body: SafeArea(child: ContentWidth(child: body)),
      ),
    );
  }

  Widget _timer(Habit habit, HabitStats stats, HabitTimer? timer) {
    final l = context.l10n;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final muted = scheme.onSurfaceVariant;
    final color = habitColorFor(habit.color);
    final clock = ref.watch(timerClockProvider);
    final today = ref.watch(todayProvider);
    final day = timer == null
        ? ref.watch(selectedDayProvider)
        : parseDayKey(timer.day);

    final running = timer?.isRunning ?? false;
    final mode = timer?.mode ?? _mode;
    final countdown = mode == TimerMode.countdown;
    final duration =
        timer?.duration ?? _picked ?? suggestedCountdown(stats, day);

    final logged = _periodValue(stats, day);
    final target = effectiveTarget(habit.type, habit.period, habit.target);
    final progress = l.timerProgress(
      habit.period == HabitPeriod.weekly
          ? l.timerThisWeek
          : dayTitle(context, day, today),
      formatMinutes(logged),
      formatMinutes(target),
    );

    void adjust(Duration delta) {
      HapticFeedback.selectionClick();
      if (timer != null) return _controller.adjust(delta);
      setState(() => _picked = adjustedCountdown(duration, delta) ?? duration);
    }

    bool canAdjust(Duration delta) =>
        adjustedCountdown(
          duration,
          delta,
          elapsed: timer?.elapsed(clock()) ?? Duration.zero,
        ) !=
        null;

    Widget ring(double size) => Ticking(
      active: running,
      builder: (context) {
        final now = clock();
        final elapsed = timer?.elapsed(now) ?? Duration.zero;
        final shown = timer?.shown(now) ?? (countdown ? duration : elapsed);
        final text = formatClock(shown);
        // La regresiva se llena al avanzar; el cronómetro, hacia la meta.
        final fraction = countdown
            ? elapsed.inMilliseconds / duration.inMilliseconds
            : (logged + elapsed.inSeconds / 60) / target;
        final ends = timer?.endsAt;
        final caption = timer == null
            ? (countdown ? l.timerReady : l.timerStopwatchHint)
            : !running
            ? l.timerPaused
            : ends != null
            ? l.timerEndsAt(
                TimeOfDay.fromDateTime(ends.toLocal()).format(context),
              )
            : l.timerRunning;

        return ProgressRing(
          size: size,
          strokeWidth: size * 0.075,
          fraction: fraction,
          animate: !running,
          color: timer != null && !running
              ? Color.lerp(color, scheme.surface, 0.45)!
              : color,
          trackColor: scheme.surfaceContainerHigh,
          child: Padding(
            padding: EdgeInsets.all(size * 0.13),
            child: MergeSemantics(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  FittedBox(
                    child: Text(
                      text,
                      style: theme.textTheme.displaySmall?.copyWith(
                        fontSize: size * 0.25,
                        letterSpacing: -1,
                        height: 1.05,
                        fontFeatures: const [FontFeature.tabularFigures()],
                        color: timer != null && !running ? muted : null,
                      ),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    caption,
                    textAlign: TextAlign.center,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodyMedium?.copyWith(color: muted),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );

    return LayoutBuilder(
      builder: (context, box) {
        final size = (box.maxHeight * 0.42).clamp(200.0, 320.0);
        return SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: box.maxHeight - 28),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    IconBadge(
                      icon: habitIconFor(habit.icon),
                      color: color,
                      size: 52,
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            habit.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.headlineSmall,
                          ),
                          Text(
                            progress,
                            style: theme.textTheme.bodyLarge?.copyWith(
                              color: muted,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                // Se elige antes de iniciar; después guarda su lugar.
                Visibility(
                  visible: timer == null,
                  maintainSize: true,
                  maintainAnimation: true,
                  maintainState: true,
                  child: PillSelector<TimerMode>(
                    columns: 2,
                    options: [
                      PillOption(TimerMode.countdown, l.timerCountdown),
                      PillOption(TimerMode.stopwatch, l.timerStopwatch),
                    ],
                    selected: mode,
                    onChanged: (m) => setState(() => _mode = m),
                  ),
                ),
                const SizedBox(height: 20),
                ring(size),
                const SizedBox(height: 24),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    if (countdown)
                      _StepButton(
                        label: '−5',
                        tooltip: l.timerLess,
                        onPressed: canAdjust(-timerStep)
                            ? () => adjust(-timerStep)
                            : null,
                      ),
                    const SizedBox(width: 24),
                    _PlayButton(
                      color: color,
                      running: running,
                      label: timer == null
                          ? l.timerStart
                          : (running ? l.timerPause : l.timerResume),
                      onPressed: timer == null
                          ? () => _start(habit, day, duration)
                          : () {
                              HapticFeedback.lightImpact();
                              _controller.toggle();
                            },
                    ),
                    const SizedBox(width: 24),
                    if (countdown)
                      _StepButton(
                        label: '+5',
                        tooltip: l.timerMore,
                        onPressed: canAdjust(timerStep)
                            ? () => adjust(timerStep)
                            : null,
                      ),
                  ],
                ),
                const SizedBox(height: 24),
                Visibility(
                  visible: timer != null,
                  maintainSize: true,
                  maintainAnimation: true,
                  maintainState: true,
                  child: Row(
                    children: [
                      Expanded(
                        child: FilledButton.tonal(
                          onPressed: _controller.discard,
                          child: Text(l.timerReset),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: FilledButton(
                          onPressed: _controller.finish,
                          child: Text(l.timerFinish),
                        ),
                      ),
                    ],
                  ),
                ),
                if (countdown && !ref.watch(timerAlertsAllowedProvider)) ...[
                  const SizedBox(height: 12),
                  Text(
                    l.timerNoAlerts,
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodySmall?.copyWith(color: muted),
                  ),
                  TextButton(
                    onPressed: ref.read(reminderServiceProvider).openSettings,
                    child: Text(l.reminderOpenSettings),
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }
}

class _StepButton extends StatelessWidget {
  final String label;
  final String tooltip;
  final VoidCallback? onPressed;

  const _StepButton({
    required this.label,
    required this.tooltip,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) => IconButton.filledTonal(
    tooltip: tooltip,
    constraints: const BoxConstraints.tightFor(width: 64, height: 64),
    onPressed: onPressed,
    icon: ExcludeSemantics(
      child: FittedBox(
        child: Text(
          label,
          style: Theme.of(context).textTheme.titleMedium?.copyWith(
            color: onPressed == null
                ? Theme.of(context).disabledColor
                : Theme.of(context).colorScheme.onSurface,
          ),
        ),
      ),
    ),
  );
}

class _PlayButton extends StatelessWidget {
  final Color color;
  final bool running;
  final String label;
  final VoidCallback onPressed;

  const _PlayButton({
    required this.color,
    required this.running,
    required this.label,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) => IconButton(
    tooltip: label,
    constraints: const BoxConstraints.tightFor(width: 92, height: 92),
    style: IconButton.styleFrom(
      backgroundColor: color,
      foregroundColor: AppColors.ink,
      shape: const CircleBorder(),
    ),
    onPressed: onPressed,
    icon: AnimatedSwitcher(
      duration: AppMotion.of(context, AppMotion.fast),
      child: Icon(
        running ? Icons.pause_rounded : Icons.play_arrow_rounded,
        key: ValueKey(running),
        size: 52,
      ),
    ),
  );
}

/// Lo que se registró al terminar.
class _Summary extends StatelessWidget {
  final Habit habit;
  final TimerResult result;
  final VoidCallback onDone;

  const _Summary({
    required this.habit,
    required this.result,
    required this.onDone,
  });

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final theme = Theme.of(context);
    final color = habitColorFor(habit.color);
    final logged = result.minutes > 0;

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
      child: Column(
        children: [
          Expanded(
            child: Center(
              child: SingleChildScrollView(
                child: Semantics(
                  liveRegion: true,
                  child: Column(
                    children: [
                      TweenAnimationBuilder<double>(
                        tween: Tween(begin: 0.7, end: 1),
                        duration: AppMotion.of(context, AppMotion.medium),
                        curve: Curves.easeOutBack,
                        builder: (_, scale, child) =>
                            Transform.scale(scale: scale, child: child),
                        child: Container(
                          width: 168,
                          height: 168,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: logged
                                ? color
                                : theme.colorScheme.surfaceContainerHigh,
                            shape: BoxShape.circle,
                          ),
                          child: logged
                              ? const AnimatedCheck(
                                  checked: true,
                                  size: 104,
                                  strokeWidth: 12,
                                  color: AppColors.ink,
                                )
                              : Icon(
                                  Icons.timer_off_rounded,
                                  size: 72,
                                  color: theme.colorScheme.onSurfaceVariant,
                                ),
                        ),
                      ),
                      const SizedBox(height: 28),
                      Text(
                        logged
                            ? l.timerLogged(
                                formatMinutes(result.minutes),
                                result.habitName,
                              )
                            : l.timerNothingLogged,
                        textAlign: TextAlign.center,
                        style: logged
                            ? theme.textTheme.headlineLarge
                            : theme.textTheme.titleLarge,
                      ),
                      if (logged && result.goalReached) ...[
                        const SizedBox(height: 8),
                        Text(
                          l.timerGoalReached,
                          textAlign: TextAlign.center,
                          style: theme.textTheme.titleMedium?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ),
          SizedBox(
            width: double.infinity,
            child: FilledButton(onPressed: onDone, child: Text(l.timerDone)),
          ),
        ],
      ),
    );
  }
}
