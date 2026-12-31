import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart' show DateFormat;

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_tokens.dart';
import '../../../../l10n/l10n_x.dart';
import '../../../../shared/widgets/progress_ring.dart';
import '../../domain/habit_progress.dart';
import '../day_label.dart';
import '../providers/habit_day_providers.dart';
import '../providers/habits_controller.dart';

/// Tira de la semana (lun–dom), deslizable hacia atrás. Cada día muestra en
/// su anillo el % de hábitos cumplidos; tocarlo lo selecciona.
class WeekStrip extends ConsumerStatefulWidget {
  const WeekStrip({super.key});

  @override
  ConsumerState<WeekStrip> createState() => _WeekStripState();
}

class _WeekStripState extends ConsumerState<WeekStrip> {
  late final PageController _pages = PageController(
    initialPage: _pageOf(ref.read(selectedDayProvider)),
  );

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  /// Semanas hacia atrás desde la actual (0 = esta semana). En UTC para que
  /// un cambio de horario no mueva la cuenta.
  int _pageOf(DateTime day) {
    DateTime utc(DateTime d) => DateTime.utc(d.year, d.month, d.day);
    final a = utc(weekStart(day));
    final b = utc(weekStart(ref.read(todayProvider)));
    return b.difference(a).inDays ~/ 7;
  }

  @override
  Widget build(BuildContext context) {
    // "Volver a hoy" (o el cambio de día) trae de regreso su semana.
    ref.listen(selectedDayProvider, (_, day) {
      if (!_pages.hasClients) return;
      final page = _pageOf(day);
      if (_pages.page?.round() == page) return;
      final duration = AppMotion.of(context, AppMotion.medium);
      if (duration == Duration.zero) {
        _pages.jumpToPage(page);
      } else {
        _pages.animateToPage(page, duration: duration, curve: AppMotion.curve);
      }
    });

    final today = ref.watch(todayProvider);
    final monday = weekStart(today);
    final weeks = _pageOf(ref.watch(firstStripDayProvider)) + 1;

    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.4,
      child: Builder(
        builder: (context) => SizedBox(
          height: 66 + MediaQuery.textScalerOf(context).scale(17),
          child: PageView.builder(
            controller: _pages,
            reverse: true,
            itemCount: weeks,
            itemBuilder: (_, page) => Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Row(
                children: [
                  for (var i = 0; i < 7; i++)
                    Expanded(
                      child: _DayCell(
                        day: DateTime(
                          monday.year,
                          monday.month,
                          monday.day - page * 7 + i,
                        ),
                        today: today,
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

class _DayCell extends ConsumerWidget {
  final DateTime day;
  final DateTime today;

  const _DayCell({required this.day, required this.today});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final future = day.isAfter(today);
    final selected = ref.watch(selectedDayProvider) == day;
    final c = ref.watch(dayCompletionProvider(day));
    final locale = Localizations.localeOf(context).toString();

    final muted = scheme.onSurfaceVariant.withValues(alpha: future ? 0.5 : 1);
    final numberColor = c.isPerfect && !future
        ? AppColors.ink
        : (future ? muted : scheme.onSurface);

    return Semantics(
      button: true,
      enabled: !future,
      selected: selected,
      label: future
          ? DateFormat.MMMMEEEEd(locale).format(day)
          : l.habitsDaySemantics(
              DateFormat.MMMMEEEEd(locale).format(day),
              c.done,
              c.total,
            ),
      excludeSemantics: true,
      onTap: future ? null : () => _select(ref),
      child: InkWell(
        key: ValueKey('day-${day.year}-${day.month}-${day.day}'),
        borderRadius: AppRadii.controlAll,
        onTap: future ? null : () => _select(ref),
        child: AnimatedContainer(
          duration: AppMotion.of(context, AppMotion.fast),
          curve: AppMotion.curve,
          margin: const EdgeInsets.symmetric(horizontal: 2),
          padding: const EdgeInsets.symmetric(vertical: 7),
          decoration: BoxDecoration(
            color: selected
                ? scheme.surfaceContainerHighest
                : scheme.surfaceContainerHighest.withValues(alpha: 0),
            borderRadius: AppRadii.controlAll,
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                DateFormat('EEEEE', locale).format(day),
                style: theme.textTheme.labelMedium?.copyWith(
                  color: selected ? scheme.onSurface : muted,
                  fontWeight: selected ? FontWeight.w800 : null,
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 2),
                child: FittedBox(
                  child: ProgressRing(
                    size: 40,
                    strokeWidth: 4,
                    fraction: future ? 0 : c.fraction,
                    color: c.isPerfect ? AppColors.spark : scheme.tertiary,
                    trackColor: scheme.onSurface.withValues(
                      alpha: future ? 0.05 : 0.13,
                    ),
                    child: AnimatedContainer(
                      duration: AppMotion.of(context, AppMotion.medium),
                      width: 40,
                      height: 40,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: AppColors.spark.withValues(
                          alpha: c.isPerfect && !future ? 1 : 0,
                        ),
                        shape: BoxShape.circle,
                      ),
                      child: Text(
                        '${day.day}',
                        style: theme.textTheme.labelLarge?.copyWith(
                          color: numberColor,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _select(WidgetRef ref) =>
      ref.read(selectedDayProvider.notifier).select(day);
}

/// Encabezado "Hoy" / "Ayer" / "Lun, 14 dic" y cuántos van.
({String title, String subtitle}) dayHeader(
  BuildContext context,
  WidgetRef ref,
) {
  final l = context.l10n;
  final day = ref.watch(selectedDayProvider);
  final c = ref.watch(dayCompletionProvider(day));
  return (
    title: dayTitle(context, day, ref.watch(todayProvider)),
    subtitle: c.isPerfect
        ? l.habitsDayPerfect
        : (c.total > 0
              ? l.habitsDayProgress(c.done, c.total)
              : DateFormat.yMMMMd(
                  Localizations.localeOf(context).toString(),
                ).format(day)),
  );
}
