import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart' show DateFormat;

import '../../../../core/database/app_database.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_tokens.dart';
import '../../../../l10n/l10n_x.dart';
import '../../../../shared/widgets/pill_selector.dart';
import '../../../../shared/widgets/primary_button.dart';
import '../../../habits/data/tables.dart';
import '../../../habits/presentation/habit_style.dart';
import '../../../habits/presentation/providers/habits_controller.dart';
import '../../../habits/presentation/widgets/habit_streak_badge.dart';
import '../../domain/challenge_progress.dart';
import '../providers/challenge_providers.dart';

/// Icono del reto global.
const IconData perfectDaysIcon = Icons.done_all_rounded;

Future<void> showNewChallengeSheet(BuildContext context) =>
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      useRootNavigator: true,
      useSafeArea: true,
      builder: (_) => const _NewChallengeSheet(),
    );

class _NewChallengeSheet extends ConsumerStatefulWidget {
  const _NewChallengeSheet();

  @override
  ConsumerState<_NewChallengeSheet> createState() => _NewChallengeSheetState();
}

class _NewChallengeSheetState extends ConsumerState<_NewChallengeSheet> {
  /// "Días perfectos".
  static const _global = -1;

  /// null = lo primero que esté libre.
  int? _choice;

  /// Índice en las duraciones del periodo; -1 = personalizada. Es un índice y
  /// no un número para que siga valiendo al pasar de días a semanas.
  int _preset = 1;
  int _custom = 14;
  bool _now = true;
  bool _saving = false;

  Future<void> _start(int choice, HabitPeriod period, int length) async {
    setState(() => _saving = true);
    final l = context.l10n;
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    final id = await ref
        .read(challengesDaoProvider)
        .start(
          habitId: choice == _global ? null : choice,
          length: length,
          period: period,
          startDate: challengeStart(ref.read(todayProvider), period, now: _now),
        );
    if (!mounted) return;
    navigator.pop();
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          id == null ? l.challengeAlreadyActive : l.challengeStarted,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final theme = Theme.of(context);
    final muted = theme.textTheme.bodySmall?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    final habits = ref.watch(activeHabitsProvider).value ?? const <Habit>[];
    final busy = {
      for (final v in ref.watch(activeChallengesProvider))
        v.challenge.habitId ?? _global,
    };
    final targets = [
      if (habits.any((h) => h.period == HabitPeriod.daily)) _global,
      for (final h in habits) h.id,
    ];
    final free = targets.where((t) => !busy.contains(t)).toList();
    final choice = free.contains(_choice) ? _choice : free.firstOrNull;
    final habit = habits.where((h) => h.id == choice).firstOrNull;
    final period = habit?.period ?? HabitPeriod.daily;
    final weekly = period == HabitPeriod.weekly;
    final max = maxChallengeLength(period);
    final presets = challengeDurations(period);
    final custom = _custom.clamp(minChallengeLength, max);
    final length = _preset < 0 ? custom : presets[_preset];
    final end = challengeEnd(
      challengeStart(ref.watch(todayProvider), period, now: _now),
      length,
      period,
    );
    final locale = Localizations.localeOf(context).toString();

    Widget heading(String text) => Padding(
      padding: const EdgeInsets.only(top: 22, bottom: 10),
      child: Text(text, style: theme.textTheme.titleSmall),
    );

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Flexible(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(l.challengeNew, style: theme.textTheme.headlineSmall),
                heading(l.challengeWhat),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final t in targets)
                      _TargetPill(
                        habit: habits.where((h) => h.id == t).firstOrNull,
                        selected: t == choice,
                        onTap: busy.contains(t)
                            ? null
                            : () => setState(() => _choice = t),
                      ),
                  ],
                ),
                if (busy.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  Text(l.challengeBusyHint, style: muted),
                ],
                if (choice == _global) ...[
                  const SizedBox(height: 10),
                  Text(l.challengePerfectDaysHint, style: muted),
                ],
                heading(l.challengeDuration),
                PillSelector<int>(
                  columns: 3,
                  options: [
                    for (final (i, n) in presets.indexed)
                      PillOption(i, habitStreakText(l, period, n)),
                    PillOption(-1, l.challengeCustom),
                  ],
                  selected: _preset,
                  onChanged: (i) => setState(() => _preset = i),
                ),
                if (_preset < 0)
                  _LengthStepper(
                    value: custom,
                    max: max,
                    label: habitStreakText(l, period, custom),
                    onChanged: (n) => setState(() => _custom = n),
                  ),
                heading(l.challengeWhen),
                PillSelector<bool>(
                  columns: 2,
                  options: [
                    PillOption(
                      true,
                      weekly ? l.challengeThisWeek : l.challengeToday,
                    ),
                    PillOption(
                      false,
                      weekly ? l.challengeNextWeek : l.challengeTomorrow,
                    ),
                  ],
                  selected: _now,
                  onChanged: (v) => setState(() => _now = v),
                ),
                const SizedBox(height: 14),
                Text(
                  l.challengeEndsOn(DateFormat.yMMMd(locale).format(end)),
                  style: muted,
                ),
              ],
            ),
          ),
        ),
        Padding(
          padding: EdgeInsets.fromLTRB(
            20,
            8,
            20,
            16 + MediaQuery.paddingOf(context).bottom,
          ),
          child: PrimaryButton(
            label: l.challengeStart,
            isLoading: _saving,
            onPressed: choice == null
                ? null
                : () => _start(choice, period, length),
          ),
        ),
      ],
    );
  }
}

/// Un hábito (o "Días perfectos") para elegir. Sin [onTap]: ya tiene un reto.
class _TargetPill extends StatelessWidget {
  final Habit? habit;
  final bool selected;
  final VoidCallback? onTap;

  const _TargetPill({
    required this.habit,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final enabled = onTap != null;
    final color = habit == null ? AppColors.spark : habitColorFor(habit!.color);
    final fg = selected
        ? AppColors.ink
        : (enabled ? scheme.onSurface : scheme.onSurfaceVariant);

    return Semantics(
      button: true,
      selected: selected,
      enabled: enabled,
      hint: enabled ? null : l.challengeAlreadyActive,
      child: Material(
        color: selected ? color : scheme.surfaceContainerHigh,
        shape: const StadiumBorder(),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: AnimatedOpacity(
            opacity: enabled ? 1 : 0.6,
            duration: AppMotion.of(context, AppMotion.fast),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    enabled
                        ? (habit == null
                              ? perfectDaysIcon
                              : habitIconFor(habit!.icon))
                        : Icons.flag_rounded,
                    size: 20,
                    color: selected || !enabled
                        ? fg
                        : readableOn(color, scheme.surfaceContainerHigh),
                  ),
                  const SizedBox(width: 8),
                  Flexible(
                    child: Text(
                      habit?.name ?? l.challengePerfectDays,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.labelLarge?.copyWith(color: fg),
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

class _LengthStepper extends StatelessWidget {
  final int value;
  final int max;
  final String label;
  final ValueChanged<int> onChanged;

  const _LengthStepper({
    required this.value,
    required this.max,
    required this.label,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Column(
        children: [
          Row(
            children: [
              IconButton.filledTonal(
                tooltip: l.challengeLess,
                onPressed: value > minChallengeLength
                    ? () => onChanged(value - 1)
                    : null,
                icon: const Icon(Icons.remove_rounded),
              ),
              Expanded(
                child: Text(
                  label,
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
              ),
              IconButton.filledTonal(
                tooltip: l.challengeMore,
                onPressed: value < max ? () => onChanged(value + 1) : null,
                icon: const Icon(Icons.add_rounded),
              ),
            ],
          ),
          Slider(
            min: minChallengeLength.toDouble(),
            max: max.toDouble(),
            value: value.toDouble(),
            semanticFormatterCallback: (_) => label,
            onChanged: (v) => onChanged(v.round()),
          ),
        ],
      ),
    );
  }
}
