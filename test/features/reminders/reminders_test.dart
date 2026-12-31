import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';

import 'package:momentum/core/database/app_database.dart';
import 'package:momentum/features/habits/data/tables.dart';
import 'package:momentum/features/habits/domain/reminder_times.dart';
import 'package:momentum/features/reminders/data/reminder_scheduler.dart';
import 'package:momentum/features/reminders/domain/reminder_plan.dart';
import 'package:momentum/features/reminders/presentation/reminder_messages.dart';
import 'package:momentum/features/reminders/presentation/providers/reminder_providers.dart';
import 'package:momentum/features/timer/presentation/providers/timer_providers.dart';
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
  String? message,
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
  reminderMessage: message,
  timeOfDay: HabitMoment.anyTime,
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
    required String timerChannelName,
    required void Function(String? payload) onTap,
  }) async => calls.add('init');

  @override
  Future<void> cancelAll() async {
    calls.add('cancelAll');
    pending.removeWhere((id, _) => id != timerNotificationId);
  }

  @override
  Future<void> cancel(int id) async {
    calls.add('cancel');
    pending.remove(id);
  }

  @override
  Future<void> schedule({
    required int id,
    required DateTime at,
    required String title,
    required String body,
    required String payload,
    NotificationKind kind = NotificationKind.reminder,
  }) async {
    if (kind == NotificationKind.timer) {
      expect(id, timerNotificationId);
      expect(timerHabitId(payload), isNotNull);
    } else {
      expect(payload, 'habits');
    }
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
    test('horas futuras hasta donde alcanza el tope, en orden', () {
      // 2 al día -> 30 días (máximo), contados desde ahora.
      final p = plan([habit()]);
      expect(p, hasLength(60));
      expect(p.take(3).map((r) => r.at), [
        DateTime(2026, 12, 19, 20), // hoy 08:00 ya pasó
        DateTime(2026, 12, 20, 8),
        DateTime(2026, 12, 20, 20),
      ]);
      expect(p.last.at, DateTime(2027, 1, 18, 8)); // corte: 18 ene 12:00
    });

    test('días hacia adelante: 64 / recordatorios por día, entre 2 y 30', () {
      expect(reminderDaysAhead(0), 30);
      expect(reminderDaysAhead(1), 30);
      expect(reminderDaysAhead(2), 30);
      expect(reminderDaysAhead(3), 21);
      expect(reminderDaysAhead(10), 6);
      expect(reminderDaysAhead(32), 2);
      expect(reminderDaysAhead(40), 2);
      expect(reminderDaysAhead(100), 2);
    });

    test('1 al día -> 30 días', () {
      final p = plan([
        habit(times: const ['20:00']),
      ]);
      expect(p, hasLength(30));
      expect(p.first.at, DateTime(2026, 12, 19, 20));
      expect(p.last.at, DateTime(2027, 1, 17, 20));
    });

    test('3 al día (entre varios hábitos) -> 21 días', () {
      final p = plan([
        habit(id: 1),
        habit(id: 2, times: const ['18:00']),
        // No cuentan para el total.
        habit(id: 3, enabled: false),
        habit(id: 4, archived: true),
      ]);
      expect(p, hasLength(63));
      expect(p.last.at, DateTime(2027, 1, 9, 8)); // corte: 9 ene 12:00
    });

    test('40 al día -> 2 días, recortado a los 64 más cercanos', () {
      final habits = [
        for (var i = 1; i <= 8; i++)
          habit(
            id: i,
            sortOrder: i,
            times: const ['13:00', '15:00', '17:00', '19:00', '21:00'],
          ),
      ];
      expect(plan(habits, limit: 1000), hasLength(80));
      final p = plan(habits);
      expect(p, hasLength(maxPendingReminders));
      expect(p.where((r) => r.at.day == 19), hasLength(40)); // hoy, completo
      expect(p.where((r) => r.at.day == 20), hasLength(24));
      expect(p.last.at, DateTime(2026, 12, 20, 17));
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
      final before = plan([habit()], today: {1: 7});
      final p = plan([habit()], today: {1: 8});
      expect(p.first.at, DateTime(2026, 12, 20, 8));
      // Solo se fue el de hoy; todos los demás siguen.
      expect(p.map((r) => r.at), before.skip(1).map((r) => r.at));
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
      // sáb 19 y dom 20 se saltan.
      expect(p.first.at, DateTime(2026, 12, 21, 21));
      expect(p.first.progress.value, 0); // semana nueva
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
      expect(p.take(3).map((r) => r.at), [
        DateTime(2026, 12, 19, 18),
        DateTime(2026, 12, 20, 18),
        DateTime(2026, 12, 21, 18),
      ]);
      // El lunes empieza semana nueva.
      expect(p.take(3).map((r) => r.progress.value), [1, 1, 0]);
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
      expect(scheduler.pending.keys, [for (var i = 1; i <= 60; i++) i]);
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

    test('mensaje propio: reemplaza al genérico, el título queda igual', () {
      const message = '¿Ya fuiste al gym, papu? 💪';
      final p = plan([habit(icon: 'gym', name: 'Gym', message: message)]);
      expect(reminderText(es, p.first), (title: '🏋️ Gym', body: message));

      // Vacío o solo espacios: el genérico.
      expect(bodyFor(habit(message: '  ')), contains('8 vasos'));
    });

    test(
      'al cumplir la meta se van los de hoy y quedan los de mañana',
      () async {
        final h = habit();
        await service.reschedule(
          ReminderInputs(habits: [h], todayValues: {1: 7}, weekValues: {}),
        );
        final today = DateTime(2026, 12, 19, 20);
        final before = scheduler.pending.values.map((r) => r.at).toList();
        expect(before.first, today);
        expect(scheduler.pending[1]!.body, contains('Llevas 7'));

        await service.reschedule(
          ReminderInputs(habits: [h], todayValues: {1: 8}, weekValues: {}),
        );
        final after = scheduler.pending.values.map((r) => r.at);
        expect(after, before.where((at) => at != today));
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

    test('con el temporizador corriendo se le guarda su lugar', () async {
      await scheduler.schedule(
        id: timerNotificationId,
        at: now.add(const Duration(minutes: 45)),
        title: 't',
        body: 'b',
        payload: 'timer:1',
        kind: NotificationKind.timer,
      );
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
          reserved: 1,
        ),
      );
      expect(scheduler.pending, hasLength(maxPendingReminders));
      expect(scheduler.pending, contains(timerNotificationId));
    });

    test('request(): varias seguidas terminan con lo más reciente', () async {
      service.init(channelName: 'x', timerChannelName: 'y', onTap: (_) {});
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
      expect(scheduler.pending[1]!.at, DateTime(2026, 12, 20, 8));

      // Sin datos nuevos (p. ej. al volver a primer plano) reusa los últimos.
      scheduler.pending.clear();
      service.request();
      await service.idle;
      expect(scheduler.pending, isNotEmpty);
    });
  });
}
