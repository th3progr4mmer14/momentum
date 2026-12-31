import 'package:flutter/material.dart';

import '../../../../l10n/l10n_x.dart';
import '../../data/tables.dart';

/// "3 días" / "2 semanas" según el periodo del hábito.
String habitStreakText(AppLocalizations l, HabitPeriod period, int count) =>
    period == HabitPeriod.weekly
    ? l.habitStreakWeeks(count)
    : l.habitStreakDays(count);

/// "🔥 N" con la racha actual. No pinta nada si la racha es 0.
class HabitStreakBadge extends StatelessWidget {
  final int streak;
  final HabitPeriod period;
  final TextStyle? style;

  const HabitStreakBadge({
    super.key,
    required this.streak,
    required this.period,
    this.style,
  });

  @override
  Widget build(BuildContext context) {
    if (streak <= 0) return const SizedBox.shrink();
    final l = context.l10n;
    final label = l.habitStreakTooltip(habitStreakText(l, period, streak));
    return Tooltip(
      message: label,
      excludeFromSemantics: true,
      child: Semantics(
        label: label,
        excludeSemantics: true,
        child: Text(
          '🔥 $streak',
          style:
              style ??
              Theme.of(
                context,
              ).textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w700),
        ),
      ),
    );
  }
}
