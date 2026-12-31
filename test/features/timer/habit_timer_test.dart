import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:momentum/core/database/app_database.dart';
import 'package:momentum/core/database/database_providers.dart';
import 'package:momentum/core/providers/providers.dart';
import 'package:momentum/features/habits/data/tables.dart';
import 'package:momentum/features/reminders/data/reminder_scheduler.dart';
import 'package:momentum/features/reminders/presentation/providers/reminder_providers.dart';
import 'package:momentum/features/timer/domain/habit_timer.dart';
import 'package:momentum/features/timer/presentation/providers/timer_providers.dart';

import '../reminders/reminders_test.dart' show FakeScheduler;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final t0 = DateTime(2026, 12, 19, 10);
  DateTime at(int minutes, [int seconds = 0]) =>
      t0.add(Duration(minutes: minutes, seconds: seconds));
  const m45 = Duration(minutes: 45);

  HabitTimer timer({
    TimerMode mode = TimerMode.countdown,
    Duration duration = m45,
  }) => HabitTimer(
    habitId: 1,
    habitName: 'Meditar',
    day: '2026-12-19',
    mode: mode,
    duration: duration,
    runningSince: t0,
  );

  group('cálculo', () {
    test('con pausas solo cuenta lo corrido', () {
      var t = timer();
      expect(t.elapsed(at(10)), const Duration(minutes: 10));
      t = t.pause(at(10));
      expect(t.isRunning, isFalse);
      expect(t.endsAt, isNull);
      expect(t.elapsed(at(60)), const Duration(minutes: 10));
      t = t.resume(at(60));
      expect(t.elapsed(at(65)), const Duration(minutes: 15));
      expect(t.remaining(at(65)), const Duration(minutes: 30));
      expect(t.endsAt, at(95));
      expect(t.isOver(at(94, 59)), isFalse);
      expect(t.isOver(at(95)), isTrue);
    });

    test(
      'la regresiva no pasa de su duración; el cronómetro no tiene tope',
      () {
        expect(timer().elapsed(at(300)), m45);
        final up = timer(mode: TimerMode.stopwatch);
        expect(up.elapsed(at(300)), const Duration(hours: 5));
        expect(up.isOver(at(300)), isFalse);
        expect(up.endsAt, isNull);
      },
    );

    test('un reloj atrasado no resta', () {
      expect(timer().elapsed(at(-10)), Duration.zero);
    });

    test('±5 min, siempre dejando algo por contar', () {
      var t = timer().adjust(timerStep, at(10));
      expect(t.duration, const Duration(minutes: 50));
      expect(t.endsAt, at(50));
      t = t.adjust(-timerStep, at(10)).adjust(-timerStep, at(10));
      expect(t.endsAt, at(40));
      // En el minuto 36 quedan 4: quitar 5 no hace nada.
      expect(t.adjust(-timerStep, at(36)).endsAt, at(40));
      // En pausa también se ajusta, y sigue en pausa.
      final paused = t.pause(at(20)).adjust(timerStep, at(30));
      expect(paused.isRunning, isFalse);
      expect(paused.remaining(at(30)), const Duration(minutes: 25));
      expect(adjustedCountdown(maxCountdown, timerStep), isNull);
      expect(
        timer(mode: TimerMode.stopwatch).adjust(timerStep, at(1)).duration,
        m45,
      );
    });

    test('redondeo al minuto: 30 s ya cuentan', () {
      int logged(int s) => loggedMinutes(Duration(seconds: s));
      expect(logged(0), 0);
      expect(logged(29), 0);
      expect(logged(30), 1);
      expect(logged(89), 1);
      expect(logged(90), 2);
      expect(logged(45 * 60), 45);
    });

    test('lo que se lee', () {
      final t = timer();
      expect(formatClock(t.shown(t0)), '45:00');
      expect(
        formatClock(t.shown(t0.add(const Duration(milliseconds: 200)))),
        '45:00',
      );
      expect(formatClock(t.shown(at(44, 59))), '00:01');
      expect(formatClock(t.shown(at(45))), '00:00');
      expect(formatClock(const Duration(hours: 1, minutes: 5)), '1:05:00');
    });

    test('guardar y leer; lo que no se entiende es null', () {
      final t = timer().pause(at(3)).resume(at(5));
      final back = HabitTimer.tryDecode(t.encode())!;
      expect(back.encode(), t.encode());
      expect(back.endsAt, t.endsAt);
      expect(HabitTimer.tryDecode(null), isNull);
      expect(HabitTimer.tryDecode('{'), isNull);
      expect(HabitTimer.tryDecode('{"habitId":"x"}'), isNull);
    });

    test('payload de la notificación', () {
      expect(timerHabitId(timerPayload(7)), 7);
      expect(timerHabitId('habits'), isNull);
      expect(timerHabitId(null), isNull);
    });
  });

  group('controlador', () {
    late AppDatabase db;
    late SharedPreferences prefs;
    late FakeScheduler scheduler;
    late DateTime now;
    late Habit habit;
    final containers = <ProviderContainer>[];

    /// Una "ejecución" de la app; otra llamada con las mismas prefs es
    /// volver a abrirla.
    ProviderContainer open() {
      final c = ProviderContainer(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          sharedPreferencesProvider.overrideWithValue(prefs),
          reminderSchedulerProvider.overrideWithValue(scheduler),
          timerClockProvider.overrideWithValue(() => now),
        ],
      );
      containers.add(c);
      c.listen(habitTimerProvider, (_, _) {});
      return c;
    }

    setUp(() async {
      SharedPreferences.setMockInitialValues({'settings_lang': 'es'});
      prefs = await SharedPreferences.getInstance();
      scheduler = FakeScheduler();
      db = AppDatabase(NativeDatabase.memory());
      now = t0;
      await db.habitsDao.createHabit(
        HabitsCompanion.insert(
          name: 'Meditar',
          color: 1,
          icon: 'meditate',
          type: HabitType.duration,
          period: HabitPeriod.daily,
          target: const Value(45),
          createdAt: Value(DateTime(2026, 12)),
        ),
      );
      habit = await db.select(db.habits).getSingle();
    });

    tearDown(() async {
      for (final c in containers) {
        c.dispose();
      }
      containers.clear();
      await db.close();
    });

    Future<void> start(
      ProviderContainer c, {
      TimerMode mode = TimerMode.countdown,
      Duration duration = m45,
      DateTime? day,
    }) async {
      await c
          .read(habitTimerProvider.notifier)
          .start(
            habit: habit,
            day: day ?? DateTime(2026, 12, 19),
            mode: mode,
            duration: duration,
          );
      await c.read(timerNotificationsProvider).idle;
    }

    Future<Map<String, int>> logs() async => {
      for (final l in await db.select(db.habitLogs).get()) l.day: l.value,
    };

    Future<void> until(bool Function() done) async {
      for (var i = 0; i < 200 && !done(); i++) {
        await Future<void>.delayed(const Duration(milliseconds: 5));
      }
      expect(done(), isTrue);
    }

    DateTime? alert() => scheduler.pending[timerNotificationId]?.at;

    test('la notificación sigue a pausar, reanudar, ±5 y terminar', () async {
      final c = open();
      final ctrl = c.read(habitTimerProvider.notifier);
      final sync = c.read(timerNotificationsProvider);
      await start(c);
      expect(alert(), at(45));
      expect(
        scheduler.pending[timerNotificationId]!.title,
        '⏱️ Meditar: ¡tiempo cumplido!',
      );

      now = at(10);
      ctrl.adjust(timerStep);
      await sync.idle;
      expect(alert(), at(50));

      ctrl.pause();
      await sync.idle;
      expect(alert(), isNull);

      now = at(30);
      ctrl.resume();
      await sync.idle;
      expect(alert(), at(70));

      // Reprogramar los recordatorios no se la lleva.
      await scheduler.cancelAll();
      expect(alert(), at(70));

      now = at(40);
      await ctrl.finish();
      await sync.idle;
      expect(alert(), isNull);
      expect(await logs(), {'2026-12-19': 20});
      final r = c.read(timerResultProvider)!;
      expect((r.minutes, r.goalReached), (20, false));
    });

    test('el cronómetro no programa nada', () async {
      final c = open();
      await start(c, mode: TimerMode.stopwatch);
      expect(scheduler.pending, isEmpty);
    });

    test('sin permiso: corre igual y se sabe que no habrá aviso', () async {
      scheduler.permission = false;
      final c = open();
      await start(c);
      expect(c.read(habitTimerProvider)!.isRunning, isTrue);
      expect(c.read(timerAlertsAllowedProvider), isFalse);
    });

    test('matar la app y reabrirla: sigue corriendo', () async {
      final a = open();
      await start(a);
      a.dispose();
      containers.remove(a);
      scheduler.pending.clear();

      now = at(20);
      final b = open();
      final t = b.read(habitTimerProvider)!;
      expect(t.isRunning, isTrue);
      expect(t.remaining(now), const Duration(minutes: 25));
      await until(() => alert() == at(45));
      expect(await logs(), isEmpty);
    });

    test('matar la app en pausa: conserva lo acumulado', () async {
      final a = open();
      await start(a);
      now = at(12);
      a.read(habitTimerProvider.notifier).pause();
      a.dispose();
      containers.remove(a);

      now = at(500);
      final t = open().read(habitTimerProvider)!;
      expect(t.isRunning, isFalse);
      expect(t.elapsed(now), const Duration(minutes: 12));
    });

    test('terminó con la app cerrada: se registra una sola vez', () async {
      final a = open();
      await start(a);
      a.dispose();
      containers.remove(a);

      now = at(180);
      final b = open();
      b.read(habitTimerProvider.notifier).check();
      await until(() => b.read(timerResultProvider) != null);
      expect(b.read(habitTimerProvider), isNull);
      expect(await logs(), {'2026-12-19': 45});
      final log = await db.select(db.habitLogs).getSingle();
      expect(log.completedAt, at(45), reason: 'cuando terminó, no al abrir');
      expect(b.read(timerResultProvider)!.goalReached, isTrue);
      await b.read(timerNotificationsProvider).idle;
      expect(alert(), isNull);

      final c = open();
      expect(c.read(habitTimerProvider), isNull);
      expect(await logs(), {'2026-12-19': 45});
    });

    test('cruza la medianoche: cuenta para el día en que empezó', () async {
      final c = open();
      now = DateTime(2026, 12, 19, 23, 40);
      await start(c);
      now = DateTime(2026, 12, 20, 0, 25);
      c.read(habitTimerProvider.notifier).check();
      await until(() => c.read(habitTimerProvider) == null);
      expect(await logs(), {'2026-12-19': 45});
    });

    test('se registra en el día seleccionado y suma a lo que había', () async {
      await db.habitsDao.setValue(habit.id, '2026-12-17', 30);
      final c = open();
      await start(
        c,
        day: DateTime(2026, 12, 17),
        duration: const Duration(minutes: 15),
      );
      now = at(15);
      await c.read(habitTimerProvider.notifier).finish();
      expect(await logs(), {'2026-12-17': 45});
      expect(c.read(timerResultProvider)!.goalReached, isTrue);
    });

    test('menos de 30 s no registra; descartar tampoco', () async {
      final c = open();
      final ctrl = c.read(habitTimerProvider.notifier);
      await start(c);
      now = at(0, 29);
      await ctrl.finish();
      expect(c.read(timerResultProvider)!.minutes, 0);

      now = t0;
      await start(c);
      now = at(20);
      ctrl.discard();
      expect(c.read(habitTimerProvider), isNull);
      expect(await logs(), isEmpty);
    });

    test('terminar dos veces seguidas registra una', () async {
      final c = open();
      final ctrl = c.read(habitTimerProvider.notifier);
      await start(c);
      now = at(10);
      await Future.wait([ctrl.finish(), ctrl.finish()]);
      expect(await logs(), {'2026-12-19': 10});
    });

    test('solo uno a la vez', () async {
      final c = open();
      await start(c);
      now = at(5);
      await start(c, mode: TimerMode.stopwatch);
      expect(c.read(habitTimerProvider)!.mode, TimerMode.countdown);
      expect(
        c.read(habitTimerProvider)!.elapsed(now),
        const Duration(minutes: 5),
      );
    });

    test('si borraron el hábito, termina sin registrar', () async {
      final c = open();
      await start(c);
      await db.habitsDao.deleteHabit(habit.id);
      now = at(20);
      await c.read(habitTimerProvider.notifier).finish();
      expect(c.read(habitTimerProvider), isNull);
      expect(c.read(timerResultProvider), isNull);
      expect(await logs(), isEmpty);
    });
  });
}
