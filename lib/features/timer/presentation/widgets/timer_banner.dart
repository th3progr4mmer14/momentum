import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/router/app_routes.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_tokens.dart';
import '../../../../l10n/l10n_x.dart';
import '../../../habits/presentation/habit_style.dart';
import '../../../habits/presentation/providers/habits_controller.dart';
import '../../domain/habit_timer.dart';
import '../providers/timer_providers.dart';
import 'ticking.dart';

/// Alto que ocupa el banner, con su separación de la barra.
const double timerBannerSpace = 68;

/// Temporizador en curso, flotando sobre la lista de hábitos. Tocarlo abre su
/// pantalla; el botón pausa o reanuda.
class TimerBanner extends ConsumerWidget {
  const TimerBanner({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final timer = ref.watch(habitTimerProvider);
    if (timer == null) return const SizedBox.shrink();
    final l = context.l10n;
    final theme = Theme.of(context);
    final habit = (ref.watch(activeHabitsProvider).value ?? const [])
        .where((h) => h.id == timer.habitId)
        .firstOrNull;
    final color = habit == null ? AppColors.spark : habitColorFor(habit.color);
    final style = theme.textTheme.titleSmall?.copyWith(color: AppColors.ink);
    final now = ref.watch(timerClockProvider);

    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(28),
        boxShadow: AppShadows.floating(theme.brightness),
      ),
      child: Material(
        color: color,
        borderRadius: BorderRadius.circular(28),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => context.push(AppRoutes.habitTimer(timer.habitId)),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(18, 4, 4, 4),
            child: MediaQuery.withClampedTextScaling(
              maxScaleFactor: 1.4,
              child: Row(
                children: [
                  const Icon(Icons.timer_rounded, color: AppColors.ink),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      habit?.name ?? timer.habitName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: style,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Ticking(
                    active: timer.isRunning,
                    builder: (_) => Text(
                      formatClock(timer.shown(now())),
                      style: style?.copyWith(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: timer.isRunning ? l.timerPause : l.timerResume,
                    color: AppColors.ink,
                    onPressed: ref.read(habitTimerProvider.notifier).toggle,
                    icon: Icon(
                      timer.isRunning
                          ? Icons.pause_rounded
                          : Icons.play_arrow_rounded,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
