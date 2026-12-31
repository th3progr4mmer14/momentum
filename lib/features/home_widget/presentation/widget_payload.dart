import 'dart:ui' show Color;

import 'package:intl/intl.dart' show DateFormat;

import '../../../core/database/app_database.dart';
import '../../../l10n/app_localizations.dart';
import '../../../shared/utils/day_key.dart';
import '../../habits/data/tables.dart';
import '../../habits/domain/day_completion.dart';
import '../../habits/domain/habit_progress.dart';
import '../../habits/domain/habit_stats.dart';
import '../../habits/presentation/habit_style.dart';
import '../../habits/presentation/providers/habit_stats_providers.dart';
import '../../habits/presentation/widgets/habit_card.dart';

/// Versión del formato; la revisa WidgetSnapshot.swift.
const int widgetPayloadVersion = 1;

/// Días que se dejan listos: hoy y los 7 siguientes.
const int widgetDaysAhead = 7;

/// El resumen que leen los widgets de iOS.
///
/// Trae hoy y también cómo se verán los próximos días si no se registra nada
/// más: a medianoche el widget cambia de día solo, sin abrir la app y sin
/// repetir en Swift las reglas de rachas y semanas.
Map<String, Object?> widgetPayload({
  required AppLocalizations l,
  required List<Habit> habits,
  required Map<int, DayValues> logs,
  required DateTime today,
}) => {
  'version': widgetPayloadVersion,
  'title': l.habitsToday,
  'openApp': l.widgetOpenApp,
  'empty': l.widgetEmpty,
  'days': [
    for (var i = 0; i <= widgetDaysAhead; i++)
      _day(l, habits, logs, DateTime(today.year, today.month, today.day + i)),
  ],
};

Map<String, Object?> _day(
  AppLocalizations l,
  List<Habit> habits,
  Map<int, DayValues> logs,
  DateTime day,
) {
  final stats = {
    for (final h in habits) h.id: statsForHabit(h, logs[h.id], day),
  };
  final completion = dayCompletion(stats.values, day);
  final monday = weekStart(day);
  final week = [
    for (var i = 0; i < 7; i++)
      DateTime(monday.year, monday.month, monday.day + i),
  ];

  // En el orden de la lista (momento del día); los pendientes primero, que
  // en el widget no caben todos.
  final items = [
    for (final moment in HabitMoment.values)
      for (final h in habits)
        if (h.timeOfDay == moment)
          (
            habit: h,
            progress: HabitProgress.of(
              type: h.type,
              period: h.period,
              target: h.target,
              todayValue: stats[h.id]!.valueOn(day),
              weekValue: week.fold(
                0,
                (sum, d) => sum + stats[h.id]!.valueOn(d),
              ),
            ),
          ),
  ];

  return {
    'day': dayKey(day),
    'streak': globalStreak(stats.values, day),
    'done': completion.done,
    'total': completion.total,
    'percent': _percent(completion),
    'summary': l.habitsDayProgress(completion.done, completion.total),
    'week': [
      for (final d in week)
        {
          'label': DateFormat('EEEEE', l.localeName).format(d),
          'number': d.day,
          'percent': d.isAfter(day)
              ? 0
              : _percent(dayCompletion(stats.values, d)),
          'today': d == day,
          'future': d.isAfter(day),
        },
    ],
    'habits': [
      for (final done in [false, true])
        for (final i in items)
          if (i.progress.isCompleted == done)
            {
              'id': i.habit.id,
              'name': i.habit.name,
              'icon': habitSymbolFor(i.habit.icon),
              'color': _hex(habitColorFor(i.habit.color)),
              'progress': i.progress.value,
              'goal': i.progress.target,
              'text': habitCompactProgress(l, i.habit, i.progress),
              'done': done,
            },
    ],
  };
}

/// 100 solo si está completo de verdad: 199 de 200 es 99.
int _percent(DayCompletion c) =>
    c.total == 0 ? 0 : (c.done * 100 / c.total).floor();

String _hex(Color c) =>
    '#${(c.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0').toUpperCase()}';
