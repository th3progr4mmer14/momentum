import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:momentum/core/database/app_database.dart';
import 'package:momentum/features/habits/data/tables.dart';
import 'package:momentum/features/habits/domain/habit_progress.dart';
import 'package:momentum/features/habits/presentation/widgets/habit_card.dart';
import 'package:momentum/l10n/app_localizations.dart';

Habit habit(
  HabitType type,
  HabitPeriod period, {
  int target = 1,
  String? unit,
}) => Habit(
  id: 1,
  name: 'Test',
  color: 0xFF5B8DEF,
  icon: 'check',
  type: type,
  target: target,
  unit: unit,
  period: period,
  sortOrder: 0,
  archived: false,
  createdAt: DateTime(2026),
  reminderEnabled: false,
  reminderTimes: '[]',
  timeOfDay: HabitMoment.anyTime,
);

String label(AppLocalizations l, Habit h, {int today = 0, int week = 0}) =>
    habitProgressLabel(
      l,
      h,
      HabitProgress.of(
        type: h.type,
        period: h.period,
        target: h.target,
        todayValue: today,
        weekValue: week,
      ),
    );

void main() {
  final es = lookupAppLocalizations(const Locale('es'));
  final en = lookupAppLocalizations(const Locale('en'));

  group('duration', () {
    test('se muestra formateado en horas y minutos', () {
      final h = habit(HabitType.duration, HabitPeriod.daily, target: 120);
      expect(label(es, h, today: 75), '1h 15m / 2h');
      expect(label(es, h, today: 45), '45m / 2h');
    });

    test('ignora una unidad guardada (bug "165 / 1 Hour")', () {
      final h = habit(
        HabitType.duration,
        HabitPeriod.daily,
        target: 60,
        unit: 'Hour',
      );
      expect(label(es, h, today: 165), '2h 45m / 1h');
    });

    test('semanal', () {
      final h = habit(HabitType.duration, HabitPeriod.weekly, target: 300);
      expect(label(es, h, today: 30, week: 165), '2h 45m / 5h esta semana');
      expect(label(en, h, today: 30, week: 165), '2h 45m / 5h this week');
    });
  });

  group('check', () {
    test('diario: Hecho / Pendiente', () {
      final h = habit(HabitType.check, HabitPeriod.daily);
      expect(label(es, h), 'Pendiente');
      expect(label(es, h, today: 1), 'Hecho');
    });

    test('semanal: días de la semana', () {
      final h = habit(HabitType.check, HabitPeriod.weekly, target: 3);
      expect(label(es, h, week: 2), '2 / 3 días esta semana');
      expect(label(en, h, week: 2), '2 / 3 days this week');

      final one = habit(HabitType.check, HabitPeriod.weekly, target: 1);
      expect(label(es, one), '0 / 1 día esta semana');
    });
  });

  group('count', () {
    test('con y sin unidad', () {
      final h = habit(HabitType.count, HabitPeriod.daily, target: 8);
      expect(label(es, h, today: 3), '3 / 8');
      final withUnit = habit(
        HabitType.count,
        HabitPeriod.weekly,
        target: 200,
        unit: 'páginas',
      );
      expect(
        label(es, withUnit, today: 20, week: 120),
        '120 / 200 páginas esta semana',
      );
    });
  });
}
