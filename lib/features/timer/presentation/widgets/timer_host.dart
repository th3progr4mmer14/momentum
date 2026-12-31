import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/database/app_database.dart';
import '../../../../l10n/l10n_x.dart';
import '../../../habits/data/tables.dart';
import '../../../habits/domain/format_minutes.dart';
import '../../../habits/presentation/providers/habits_controller.dart';
import '../providers/timer_providers.dart';

/// "+45m a Meditar · Meta cumplida 🎉".
String timerResultText(AppLocalizations l, TimerResult r) {
  if (r.minutes == 0) return l.timerNothingLogged;
  final text = l.timerLogged(formatMinutes(r.minutes), r.habitName);
  return r.goalReached ? l.timerLoggedGoal(text) : text;
}

/// Envuelve la app: restaura el temporizador al abrirla, lo revisa al volver
/// a primer plano y avisa del resultado si su pantalla no está abierta.
class TimerHost extends ConsumerStatefulWidget {
  final Widget child;

  const TimerHost({super.key, required this.child});

  @override
  ConsumerState<TimerHost> createState() => _TimerHostState();
}

class _TimerHostState extends ConsumerState<TimerHost> {
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    ref.listenManual(habitTimerProvider, (_, _) {}, fireImmediately: true);
    ref.listenManual(timerResultProvider, (_, r) => _announce(r));
    ref.listenManual(activeHabitsProvider, (_, v) => _checkHabit(v.value));
    _lifecycle = AppLifecycleListener(
      onResume: () => ref.read(habitTimerProvider.notifier).check(),
    );
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  /// Borrado, archivado o ya no es de tiempo: no hay dónde registrar.
  void _checkHabit(List<Habit>? habits) {
    final timer = ref.read(habitTimerProvider);
    if (habits == null || timer == null) return;
    final ok = habits.any(
      (h) => h.id == timer.habitId && h.type == HabitType.duration,
    );
    if (!ok) ref.read(habitTimerProvider.notifier).discard();
  }

  Future<void> _announce(TimerResult? result) async {
    if (result == null) return;
    // Si se llegó tocando la notificación, su pantalla está por abrirse.
    await Future<void>.delayed(const Duration(milliseconds: 500));
    if (!mounted || ref.read(timerResultProvider) != result) return;
    final open = ref.read(timerScreenPresenceProvider).habitId;
    if (open == result.habitId) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(timerResultText(context.l10n, result))),
    );
    ref.read(timerResultProvider.notifier).clear();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
