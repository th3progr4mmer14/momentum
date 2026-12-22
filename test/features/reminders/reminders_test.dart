import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';

import 'package:momentum/core/database/app_database.dart';
import 'package:momentum/features/habits/data/tables.dart';
import 'package:momentum/features/habits/domain/reminder_times.dart';
import 'package:momentum/features/reminders/data/reminder_scheduler.dart';
import 'package:momentum/features/reminders/domain/reminder_plan.dart';
import 'package:momentum/features/reminders/presentation/reminder_messages.dart';
import 'package:momentum/features/reminders/presentation/providers/reminder_providers.dart';
import 'package:momentum/l10n/app_localizations.dart';

/// Sábado 19 dic 2026, 12:00. Semana actual: lun 14 – dom 20.
final now = DateTime(2026, 12, 19, 12);

Habit habit({
  int id = 1,
  String name = 'Agua',
  String icon = 'water',
  HabitType type = HabitType.count,
  HabitPeriod period = HabitPeriod.daily,
  int target = 8,
  String? unit = 'vasos',
  List<String> times = const ['08:00', '20:00'],
  bool enabled = true,
  bool archived = false,
  int sortOrder = 0,
}) => Habit(
  id: id,
  name: name,
  color: 0xFF5B8DEF,
  icon: icon,
  type: type,
  target: target,
  unit: unit,
  period: period,
  sortOrder: sortOrder,
  archived: archived,
  createdAt: DateTime(2026),
  reminderEnabled: enabled,
  reminderTimes: encodeReminderTimes(times.map(ReminderTime.tryParse).nonNulls),
);

List<PlannedReminder> plan(
  List<Habit> habits, {
  Map<int, int> today = const {},
  Map<int, int> week = const {},
  int limit = maxPendingReminders,
}) => planReminders(
  habits: habits,
  todayValues: today,
  weekValues: week,
  now: now,
  limit: limit,
);

/// Programador falso: guarda lo pendiente como lo haría iOS.
class FakeScheduler implements ReminderScheduler {
  final pending = <int, ({DateTime at, String title, String body})>{};
  final calls = <String>[];
  bool permission = true;

  @override
  Future<void> init({
    required String channelName,
    required void Function(String? payload) onTap,
  }) async => calls.add('init');

  @override
  Future<void> cancelAll() async {
    calls.add('cancelAll');
    pending.clear();
  }

  @override
  Future<void> schedule({
    required int id,
    required DateTime at,
    required String title,
    required String body,
    required String payload,
  }) async {
    expect(payload, 'habits');
    calls.add('schedule');
    pending[id] = (at: at, title: title, body: body);
  }

  @override
  Future<bool> requestPermission() async => permission;

  @override
  Future<void> openSettings() async => calls.add('openSettings');
}

void main() {
  final es = lookupAppLocalizations(const Locale('es'));

  group('qué se programa', () {
    test('horas futuras de las próximas 48 h, en orden', () {
      final p = plan([habit()]);
      expect(p.map((r) => r.at), [
        DateTime(2026, 12, 19, 20), // hoy 08:00 ya pasó
        DateTime(2026, 12, 20, 8),
        DateTime(2026, 12, 20, 20),
        DateTime(2026, 12, 21, 8), // 21 a las 20:00 queda fuera de 48 h
      ]);
    });

    test('apagados, archivados o sin horas no se programan', () {
      expect(
        plan([
          habit(id: 1, enabled: false),
          habit(id: 2, archived: true),
          habit(id: 3, times: const []),
        ]),
        isEmpty,
      );
    });

    test('diario cumplido hoy: nada hoy, mañana sí (en ceros)', () {
      final p = plan([habit()], today: {1: 8});
      expect(p.first.at, DateTime(2026, 12, 20, 8));
      expect(p.every((r) => r.at.day != 19), isTrue);
      expect(p.first.progress.value, 0);
    });

    test('semanal cumplido: nada el resto de la semana, el lunes sí', () {
      final h = habit(
        period: HabitPeriod.weekly,
        target: 200,
        unit: 'páginas',
        times: const ['21:00'],
      );
      final p = plan([h], week: {1: 200});
      // sáb 19 y dom 20 se saltan; lun 21 21:00 queda fuera de 48 h.
      expect(p, isEmpty);

      final p2 = plan([h.copyWith(reminderTimes: '["09:00"]')], week: {1: 200});
      expect(p2.single.at, DateTime(2026, 12, 21, 9));
      expect(p2.single.progress.value, 0); // semana nueva
    });

    test('semanal: también suena diario mientras no se cumpla', () {
      final h = habit(
        type: HabitType.check,
        period: HabitPeriod.weekly,
        target: 3,
        unit: null,
        times: const ['18:00'],
      );
      final p = plan([h], week: {1: 1});
      // lun 21 18:00 queda fuera de las 48 h (terminan lun 21 12:00).
      expect(p.map((r) => r.at), [
        DateTime(2026, 12, 19, 18),
        DateTime(2026, 12, 20, 18),
      ]);
      expect(p.first.progress.value, 1);
    });

    test('Sí/No semanal ya marcado hoy: hoy no molesta', () {
      final h = habit(
        type: HabitType.check,
        period: HabitPeriod.weekly,
        target: 3,
        unit: null,
        times: const ['18:00'],
      );
      final p = plan([h], today: {1: 1}, week: {1: 1});
      expect(p.first.at, DateTime(2026, 12, 20, 18));
    });

    test('tope de 64: se quedan los más cercanos', () {
      final habits = [
        for (var i = 1; i <= 14; i++)
          habit(
            id: i,
            sortOrder: i,
            times: const ['13:00', '15:00', '17:00', '19:00', '21:00'],
          ),
      ];
      final all = plan(habits, limit: 1000);
      expect(all.length, greaterThan(maxPendingReminders));

      final p = plan(habits);
      expect(p, hasLength(maxPendingReminders));
      (int, DateTime) key(PlannedReminder r) => (r.habit.id, r.at);
      expect(p.map(key), all.take(maxPendingReminders).map(key));
      for (var i = 1; i < p.length; i++) {
        expect(p[i].at.isBefore(p[i - 1].at), isFalse);
      }
      // Ninguno de los que quedaron fuera es más cercano que el último.
      expect(
        all.skip(maxPendingReminders).every((r) => !r.at.isBefore(p.last.at)),
        isTrue,
      );
    });
  });

  group('ReminderService', () {
    late FakeScheduler scheduler;
    late ReminderService service;

    setUp(() {
      scheduler = FakeScheduler();
      service = ReminderService(scheduler, l10n: () => es, now: () => now);
    });

    String bodyFor(Habit h, {int today = 0, int week = 0}) {
      final plan = planReminders(
        habits: [h],
        todayValues: {h.id: today},
        weekValues: {h.id: week},
        now: now,
      );
      expect(plan, isNotEmpty);
      return reminderText(es, plan.first).body;
    }

    test('cancela todo y luego programa, con ids y título con emoji', () async {
      await service.reschedule(
        ReminderInputs(habits: [habit()], todayValues: {1: 3}, weekValues: {}),
      );
      expect(scheduler.calls.first, 'cancelAll');
      expect(scheduler.pending.keys, [1, 2, 3, 4]);
      expect(scheduler.pending[1]!.title, '💧 Agua');
      expect(scheduler.pending[1]!.at, DateTime(2026, 12, 19, 20));
    });

    test('mensajes por tipo', () {
      expect(
        bodyFor(habit(), today: 3),
        '¿Ya completaste tus 8 vasos? Llevas 3.',
      );
      expect(bodyFor(habit(unit: null), today: 3), 'Llevas 3 de 8 hoy.');
      expect(
        bodyFor(
          habit(type: HabitType.duration, target: 60, unit: null),
          today: 15,
        ),
        'Te faltan 45m para tu meta de hoy.',
      );
      expect(
        bodyFor(
          habit(
            type: HabitType.duration,
            period: HabitPeriod.weekly,
            target: 180,
            unit: null,
          ),
          week: 60,
        ),
        'Te faltan 2h para tu meta de esta semana.',
      );
      expect(
        bodyFor(habit(type: HabitType.check, target: 1, unit: null)),
        '¿Ya lo hiciste hoy? Márcalo en Momentum.',
      );
      expect(
        bodyFor(
          habit(
            name: 'Gym',
            icon: 'gym',
            type: HabitType.check,
            period: HabitPeriod.weekly,
            target: 3,
            unit: null,
          ),
          week: 1,
        ),
        '¿Ya lo hiciste hoy? 1 / 3 días esta semana',
      );
      expect(
        bodyFor(
          habit(period: HabitPeriod.weekly, target: 200, unit: 'páginas'),
          week: 120,
        ),
        'Llevas 120 / 200 páginas esta semana.',
      );
    });

    test(
      'al cumplir la meta se van los de hoy y quedan los de mañana',
      () async {
        final h = habit();
        await service.reschedule(
          ReminderInputs(habits: [h], todayValues: {1: 7}, weekValues: {}),
        );
        expect(scheduler.pending.values.map((r) => r.at.day), contains(19));
        expect(scheduler.pending[1]!.body, contains('Llevas 7'));

        await service.reschedule(
          ReminderInputs(habits: [h], todayValues: {1: 8}, weekValues: {}),
        );
        final days = scheduler.pending.values.map((r) => r.at.day);
        expect(days, isNot(contains(19)));
        expect(days, containsAll([20, 21]));
        // Mañana empieza en ceros.
        expect(scheduler.pending[1]!.body, contains('Llevas 0'));
      },
    );

    test('pausa global: solo cancela', () async {
      await service.reschedule(
        ReminderInputs(
          habits: [habit()],
          todayValues: {},
          weekValues: {},
          paused: true,
        ),
      );
      expect(scheduler.calls, ['cancelAll']);
      expect(scheduler.pending, isEmpty);
    });

    test('tope de 64 aunque haya muchos hábitos', () async {
      await service.reschedule(
        ReminderInputs(
          habits: [
            for (var i = 1; i <= 20; i++)
              habit(
                id: i,
                times: const ['13:00', '15:00', '17:00', '19:00', '21:00'],
              ),
          ],
          todayValues: {},
          weekValues: {},
        ),
      );
      expect(scheduler.pending, hasLength(maxPendingReminders));
    });

    test('request(): varias seguidas terminan con lo más reciente', () async {
      service.init(channelName: 'x', onTap: (_) {});
      for (var v = 0; v <= 8; v++) {
        service.request(
          ReminderInputs(
            habits: [habit()],
            todayValues: {1: v},
            weekValues: {},
          ),
        );
      }
      await service.idle;
      expect(scheduler.calls.first, 'init');
      expect(
        scheduler.pending.values.map((r) => r.at.day),
        isNot(contains(19)),
      );

      // Sin datos nuevos (p. ej. al volver a primer plano) reusa los últimos.
      scheduler.pending.clear();
      service.request();
      await service.idle;
      expect(scheduler.pending, isNotEmpty);
    });
  });
}
