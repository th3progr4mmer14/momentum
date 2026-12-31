import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/router/app_routes.dart';
import '../../../../core/theme/app_tokens.dart';
import '../../../../l10n/l10n_x.dart';
import '../../../../shared/widgets/confetti_burst.dart';
import '../../../../shared/widgets/confirm_dialog.dart';
import '../../../../shared/widgets/content_width.dart';
import '../../../../shared/widgets/empty_state.dart';
import '../../../../shared/widgets/page_header.dart';
import '../../../backup/presentation/providers/backup_providers.dart';
import '../../../backup/presentation/widgets/backup_reminder_banner.dart';
import '../../../challenges/presentation/providers/challenge_providers.dart';
import '../../../timer/presentation/providers/timer_providers.dart';
import '../../../timer/presentation/widgets/timer_banner.dart';
import '../../data/tables.dart';
import '../../domain/day_completion.dart';
import '../day_label.dart';
import '../habit_style.dart';
import '../providers/habit_day_providers.dart';
import '../providers/habit_stats_providers.dart';
import '../providers/habits_controller.dart';
import '../widgets/habit_adjust_sheet.dart';
import '../widgets/habit_card.dart';
import '../widgets/week_strip.dart';

class HabitsScreen extends ConsumerStatefulWidget {
  const HabitsScreen({super.key});

  @override
  ConsumerState<HabitsScreen> createState() => _HabitsScreenState();
}

class _HabitsScreenState extends ConsumerState<HabitsScreen> {
  /// Ids archivados con swipe: se ocultan al instante (Dismissible lo exige)
  /// mientras el stream de la BD emite la lista nueva.
  final _dismissed = <int>{};
  final _confetti = GlobalKey<ConfettiBurstState>();

  void _celebrate() {
    HapticFeedback.heavyImpact();
    _confetti.currentState?.play();
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final items = ref.watch(habitsWithProgressProvider);
    final header = dayHeader(context, ref);
    final hasHabits = items.value?.isNotEmpty ?? false;
    final hasTimer = ref.watch(habitTimerProvider.select((t) => t != null));

    return Scaffold(
      body: Stack(
        children: [
          SafeArea(
            bottom: false,
            child: ContentWidth(
              maxWidth: 760,
              child: Column(
                children: [
                  PageHeader(
                    title: header.title,
                    subtitle: hasHabits ? header.subtitle : null,
                    actions: [
                      if (hasHabits) const _GlobalStreak(),
                      const SizedBox(width: 10),
                      IconButton.filled(
                        tooltip: l.habitAdd,
                        iconSize: 28,
                        constraints: const BoxConstraints.tightFor(
                          width: 48,
                          height: 48,
                        ),
                        onPressed: () => context.push(AppRoutes.habitNew),
                        icon: const Icon(Icons.add_rounded),
                      ),
                    ],
                  ),
                  if (hasHabits) ...[const WeekStrip(), const _BackToToday()],
                  Expanded(
                    child: items.when(
                      loading: () =>
                          const Center(child: CircularProgressIndicator()),
                      error: (_, _) => EmptyState(
                        icon: Icons.error_outline,
                        title: l.errorGeneric,
                      ),
                      data: _list,
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (hasTimer)
            Positioned(
              left: 20,
              right: 20,
              bottom: MediaQuery.paddingOf(context).bottom,
              child: Center(
                heightFactor: 1,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 440),
                  child: const TimerBanner(),
                ),
              ),
            ),
          Positioned.fill(
            child: ConfettiBurst(key: _confetti, colors: habitColors),
          ),
        ],
      ),
    );
  }

  Widget _list(List<HabitWithProgress> all) {
    final l = context.l10n;
    // Limpia los ids que ya no vienen en la lista.
    _dismissed.retainAll(all.map((i) => i.habit.id));
    final list = all.where((i) => !_dismissed.contains(i.habit.id)).toList();
    final bottom = MediaQuery.paddingOf(context).bottom;

    if (list.isEmpty) {
      return Padding(
        padding: EdgeInsets.only(bottom: bottom),
        child: EmptyState(
          icon: Icons.bolt_rounded,
          title: l.habitsEmpty,
          subtitle: l.habitsEmptyHint,
          action: FilledButton.icon(
            onPressed: () => context.push(AppRoutes.habitNew),
            icon: const Icon(Icons.add_rounded),
            label: Text(l.habitCreateFirst),
          ),
        ),
      );
    }

    return ListView(
      padding: EdgeInsets.fromLTRB(
        16,
        8,
        16,
        bottom +
            24 +
            (ref.watch(habitTimerProvider.select((t) => t != null))
                ? timerBannerSpace
                : 0),
      ),
      children: [
        if (ref.watch(showBackupReminderProvider)) const BackupReminderBanner(),
        for (final moment in HabitMoment.values)
          if (list.where((i) => i.habit.timeOfDay == moment).toList()
              case final items when items.isNotEmpty)
            _MomentSection(
              key: ValueKey(moment),
              moment: moment,
              items: items,
              onArchived: (id) => setState(() => _dismissed.add(id)),
              onDayCompleted: _celebrate,
            ),
      ],
    );
  }
}

/// 🔥 con los días seguidos en que se cumplieron todos los hábitos.
class _GlobalStreak extends ConsumerWidget {
  const _GlobalStreak();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final streak = ref.watch(globalStreakProvider);
    final theme = Theme.of(context);
    final label = context.l10n.globalStreakTooltip(streak);
    return Tooltip(
      message: label,
      excludeFromSemantics: true,
      triggerMode: TooltipTriggerMode.tap,
      showDuration: const Duration(seconds: 4),
      child: Semantics(
        label: label,
        excludeSemantics: true,
        child: Container(
          key: const ValueKey('global-streak'),
          height: 48,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          decoration: ShapeDecoration(
            color: theme.colorScheme.surfaceContainerHigh,
            shape: const StadiumBorder(),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Opacity(
                opacity: streak > 0 ? 1 : 0.45,
                child: const Text('🔥', style: TextStyle(fontSize: 18)),
              ),
              const SizedBox(width: 6),
              Text(
                '$streak',
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _BackToToday extends ConsumerWidget {
  const _BackToToday();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final today = ref.watch(todayProvider);
    final past = ref.watch(selectedDayProvider) != today;
    return AnimatedSize(
      duration: AppMotion.of(context, AppMotion.fast),
      curve: AppMotion.curve,
      child: past
          ? TextButton.icon(
              onPressed: () =>
                  ref.read(selectedDayProvider.notifier).select(today),
              icon: const Icon(Icons.today_rounded, size: 20),
              label: Text(context.l10n.habitsBackToToday),
            )
          : const SizedBox(width: double.infinity),
    );
  }
}

/// Sección colapsable de un momento del día.
class _MomentSection extends ConsumerWidget {
  final HabitMoment moment;
  final List<HabitWithProgress> items;
  final ValueChanged<int> onArchived;
  final VoidCallback onDayCompleted;

  const _MomentSection({
    super.key,
    required this.moment,
    required this.items,
    required this.onArchived,
    required this.onDayCompleted,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    final collapsed = ref.watch(collapsedMomentsProvider).contains(moment);
    final done = items.where((i) => i.progress.isCompleted).length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          button: true,
          expanded: !collapsed,
          child: InkWell(
            borderRadius: AppRadii.controlAll,
            onTap: () =>
                ref.read(collapsedMomentsProvider.notifier).toggle(moment),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(6, 14, 6, 10),
              child: Row(
                children: [
                  Icon(momentIcon(moment), size: 20, color: muted),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      momentLabel(context.l10n, moment),
                      style: theme.textTheme.titleSmall,
                    ),
                  ),
                  Text(
                    '$done/${items.length}',
                    style: theme.textTheme.labelMedium?.copyWith(color: muted),
                  ),
                  const SizedBox(width: 4),
                  AnimatedRotation(
                    turns: collapsed ? -0.25 : 0,
                    duration: AppMotion.of(context, AppMotion.fast),
                    child: Icon(Icons.expand_more_rounded, color: muted),
                  ),
                ],
              ),
            ),
          ),
        ),
        AnimatedSize(
          duration: AppMotion.of(context, AppMotion.medium),
          curve: AppMotion.curve,
          alignment: Alignment.topCenter,
          child: collapsed
              ? const SizedBox(width: double.infinity)
              : Column(
                  children: [
                    for (final item in items)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: _HabitTile(
                          key: ValueKey(item.habit.id),
                          item: item,
                          onArchived: () => onArchived(item.habit.id),
                          onDayCompleted: onDayCompleted,
                        ),
                      ),
                  ],
                ),
        ),
      ],
    );
  }
}

class _HabitTile extends ConsumerWidget {
  final HabitWithProgress item;
  final VoidCallback onArchived;
  final VoidCallback onDayCompleted;

  const _HabitTile({
    super.key,
    required this.item,
    required this.onArchived,
    required this.onDayCompleted,
  });

  /// Aplica un cambio al día seleccionado. Si con él se cumple la meta,
  /// vibra; si además era el último hábito pendiente del día, celebra.
  Future<void> _apply(
    WidgetRef ref,
    int newDayValue,
    Future<void> Function() action,
  ) async {
    final before = item.progress;
    final completes =
        !before.isCompleted && before.withToday(newDayValue).isCompleted;
    final closesDay = completes && _isLastPending(ref);
    await action();
    if (closesDay) {
      onDayCompleted();
    } else if (completes) {
      await HapticFeedback.mediumImpact();
    }
  }

  /// ¿Todos los demás hábitos diarios del día ya están cumplidos?
  bool _isLastPending(WidgetRef ref) {
    if (item.habit.period != HabitPeriod.daily) return false;
    final others = {...ref.read(habitStatsMapProvider)}..remove(item.habit.id);
    final c = dayCompletion(others.values, ref.read(selectedDayProvider));
    return c.done == c.total;
  }

  void _onAction(WidgetRef ref, HabitsController ctrl) {
    final habit = item.habit;
    final value = item.progress.todayValue;
    switch (habit.type) {
      case HabitType.check:
        final done = !item.progress.doneToday;
        _apply(ref, done ? 1 : 0, () => ctrl.setDone(habit.id, done));
      case HabitType.count:
        _apply(ref, value + 1, () => ctrl.add(habit.id, 1));
      case HabitType.duration:
        _apply(
          ref,
          value + habitDurationStep,
          () => ctrl.add(habit.id, habitDurationStep),
        );
    }
  }

  Future<void> _onLongPress(
    BuildContext context,
    WidgetRef ref,
    HabitsController ctrl,
  ) async {
    final day = ref.read(selectedDayProvider);
    final value = await showHabitAdjustSheet(
      context,
      habit: item.habit,
      dayValue: item.progress.todayValue,
      title: day == ref.read(todayProvider)
          ? context.l10n.habitAdjustTitle
          : context.l10n.habitAdjustTitleDay(shortDate(context, day)),
    );
    if (value == null || !context.mounted) return;
    await _apply(ref, value, () => ctrl.setValue(item.habit.id, value));
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final scheme = Theme.of(context).colorScheme;
    final habit = item.habit;
    // watch: el controlador lleva el día seleccionado.
    final ctrl = ref.watch(habitsControllerProvider);
    final streak = ref.watch(
      habitStreaksProvider.select((m) => m[habit.id]?.current ?? 0),
    );

    return Dismissible(
      key: ValueKey(habit.id),
      direction: DismissDirection.endToStart,
      background: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 24),
        decoration: BoxDecoration(
          color: scheme.surfaceContainerHighest,
          borderRadius: AppRadii.cardAll,
        ),
        child: Icon(Icons.archive_outlined, color: scheme.onSurface),
      ),
      confirmDismiss: (_) => showConfirmDialog(
        context,
        title: l.habitArchiveTitle,
        message: l.habitArchiveConfirm(habit.name),
        confirmLabel: l.habitArchive,
      ),
      onDismissed: (_) {
        onArchived();
        ctrl.archive(habit.id);
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(l.habitArchived)));
      },
      child: HabitCard(
        habit: habit,
        progress: item.progress,
        streak: streak,
        recent: item.recent,
        challenge: ref.watch(
          habitChallengesProvider.select((m) => m[habit.id]),
        ),
        onTap: () => context.push(AppRoutes.habitEdit(habit.id)),
        onAction: () => _onAction(ref, ctrl),
        onTimer: habit.type == HabitType.duration
            ? () => context.push(AppRoutes.habitTimer(habit.id))
            : null,
        onActionLongPress: habit.type == HabitType.check
            ? null
            : () => _onLongPress(context, ref, ctrl),
      ),
    );
  }
}
