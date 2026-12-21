import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/router/app_routes.dart';
import '../../../../l10n/l10n_x.dart';
import '../../../../shared/widgets/app_scaffold.dart';
import '../../../../shared/widgets/confirm_dialog.dart';
import '../../../../shared/widgets/content_width.dart';
import '../../../../shared/widgets/empty_state.dart';
import '../../../backup/presentation/providers/backup_providers.dart';
import '../../../backup/presentation/widgets/backup_reminder_banner.dart';
import '../../data/tables.dart';
import '../providers/habit_stats_providers.dart';
import '../providers/habits_controller.dart';
import '../widgets/habit_adjust_sheet.dart';
import '../widgets/habit_card.dart';

class HabitsScreen extends ConsumerStatefulWidget {
  const HabitsScreen({super.key});

  @override
  ConsumerState<HabitsScreen> createState() => _HabitsScreenState();
}

class _HabitsScreenState extends ConsumerState<HabitsScreen> {
  /// Ids archivados con swipe: se ocultan al instante (Dismissible lo exige)
  /// mientras el stream de la BD emite la lista nueva.
  final _dismissed = <int>{};

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final items = ref.watch(habitsWithProgressProvider);
    final showBackupReminder = ref.watch(showBackupReminderProvider);

    return AppScaffold(
      title: l.navHabits,
      currentRoute: AppRoutes.habits,
      actions: [
        IconButton(
          tooltip: l.habitStatsTitle,
          icon: const Icon(Icons.insights_outlined),
          onPressed: () => context.push(AppRoutes.habitStats),
        ),
      ],
      floatingActionButton: FloatingActionButton(
        tooltip: l.habitAdd,
        onPressed: () => context.push(AppRoutes.habitNew),
        child: const Icon(Icons.add),
      ),
      body: ContentWidth(
        maxWidth: 900,
        child: items.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (_, _) =>
              EmptyState(icon: Icons.error_outline, title: l.errorGeneric),
          data: (all) {
            // Limpia los ids que ya no vienen en la lista.
            _dismissed.retainAll(all.map((i) => i.habit.id));
            final list = all
                .where((i) => !_dismissed.contains(i.habit.id))
                .toList();

            if (list.isEmpty) {
              return Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  EmptyState(
                    icon: Icons.task_alt,
                    title: l.habitsEmpty,
                    subtitle: l.habitsEmptyHint,
                  ),
                  FilledButton.icon(
                    onPressed: () => context.push(AppRoutes.habitNew),
                    icon: const Icon(Icons.add),
                    label: Text(l.habitCreateFirst),
                  ),
                ],
              );
            }
            // El banner de respaldo va como primer elemento de la lista
            // (solo cuando hay hábitos que respaldar).
            final offset = showBackupReminder ? 1 : 0;
            return ListView.builder(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
              itemCount: list.length + offset,
              itemBuilder: (context, index) {
                if (index < offset) {
                  return const Padding(
                    padding: EdgeInsets.only(bottom: 8),
                    child: BackupReminderBanner(),
                  );
                }
                final item = list[index - offset];
                return _HabitTile(
                  item: item,
                  onArchived: () =>
                      setState(() => _dismissed.add(item.habit.id)),
                );
              },
            );
          },
        ),
      ),
    );
  }
}

class _HabitTile extends ConsumerWidget {
  final HabitWithProgress item;
  final VoidCallback onArchived;

  const _HabitTile({required this.item, required this.onArchived});

  /// Aplica un cambio al día de hoy y vibra si con él se cumple la meta.
  Future<void> _apply(int newTodayValue, Future<void> Function() action) async {
    final before = item.progress;
    final after = before.withToday(newTodayValue);
    await action();
    if (!before.isCompleted && after.isCompleted) {
      await HapticFeedback.mediumImpact();
    }
  }

  void _onAction(HabitsController ctrl) {
    final habit = item.habit;
    final today = item.progress.todayValue;
    switch (habit.type) {
      case HabitType.check:
        final done = !item.progress.doneToday;
        _apply(done ? 1 : 0, () => ctrl.setDone(habit.id, done));
      case HabitType.count:
        _apply(today + 1, () => ctrl.add(habit.id, 1));
      case HabitType.duration:
        _apply(
          today + habitDurationStep,
          () => ctrl.add(habit.id, habitDurationStep),
        );
    }
  }

  Future<void> _onLongPress(BuildContext context, HabitsController ctrl) async {
    final value = await showHabitAdjustSheet(
      context,
      habit: item.habit,
      todayValue: item.progress.todayValue,
    );
    if (value == null) return;
    await _apply(value, () => ctrl.setToday(item.habit.id, value));
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final habit = item.habit;
    final ctrl = ref.read(habitsControllerProvider);
    final streak = ref.watch(
      habitStreaksProvider.select((m) => m[habit.id]?.current ?? 0),
    );

    return Dismissible(
      key: ValueKey(habit.id),
      direction: DismissDirection.endToStart,
      background: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 20),
        margin: const EdgeInsets.symmetric(vertical: 4),
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.secondaryContainer,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Icon(
          Icons.archive_outlined,
          color: Theme.of(context).colorScheme.onSecondaryContainer,
        ),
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
        onTap: () => context.push(AppRoutes.habitEdit(habit.id)),
        onAction: () => _onAction(ctrl),
        onActionLongPress: habit.type == HabitType.check
            ? null
            : () => _onLongPress(context, ctrl),
      ),
    );
  }
}
