import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:momentum/core/database/app_database.dart';
import 'package:momentum/core/database/database_providers.dart';
import 'package:momentum/core/providers/providers.dart';
import 'package:momentum/core/router/app_router.dart';
import 'package:momentum/core/router/app_routes.dart';
import 'package:momentum/core/theme/app_theme.dart';
import 'package:momentum/features/habits/data/tables.dart';
import 'package:momentum/features/habits/presentation/providers/habits_controller.dart';
import 'package:momentum/features/reminders/presentation/providers/reminder_providers.dart';
import 'package:momentum/features/timer/presentation/providers/timer_providers.dart';
import 'package:momentum/features/timer/presentation/widgets/timer_banner.dart';
import 'package:momentum/features/timer/presentation/widgets/timer_host.dart';
import 'package:momentum/l10n/app_localizations.dart';

import '../reminders/reminders_test.dart' show FakeScheduler;

void main() {
  late AppDatabase db;
  late SharedPreferences prefs;
  late FakeScheduler scheduler;
  late List<bool> wakelock;
  late ProviderContainer container;
  final today = DateTime(2026, 12, 19);

  setUp(() async {
    SharedPreferences.setMockInitialValues({
      'backup_last_at': today.toUtc().toIso8601String(), // sin su banner
    });
    prefs = await SharedPreferences.getInstance();
    db = AppDatabase(NativeDatabase.memory());
    scheduler = FakeScheduler();
    wakelock = [];
  });
  tearDown(() => db.close());

  Future<int> newHabit(String name, {int target = 45}) =>
      db.habitsDao.createHabit(
        HabitsCompanion.insert(
          name: name,
          color: 0xFFB865FF,
          icon: 'meditate',
          type: HabitType.duration,
          period: HabitPeriod.daily,
          target: Value(target),
          createdAt: Value(DateTime(2026, 12)),
        ),
      );

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 8; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 5)),
      );
      await tester.pump(const Duration(milliseconds: 1));
      await tester.pumpAndSettle();
    }
  }

  Future<void> pumpApp(
    WidgetTester tester, {
    Size size = const Size(402, 874),
    double textScale = 1,
  }) async {
    // El historial ya está revisado: sin su aviso de medallas de por medio.
    await tester.runAsync(() => db.challengesDao.evaluate(today));
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final zero = tester.binding.clock.now();
    container = ProviderContainer(
      overrides: [
        appDatabaseProvider.overrideWithValue(db),
        sharedPreferencesProvider.overrideWithValue(prefs),
        todayProvider.overrideWithValue(today),
        reminderSchedulerProvider.overrideWithValue(scheduler),
        wakelockProvider.overrideWithValue((on) async => wakelock.add(on)),
        // Avanza junto con tester.pump().
        timerClockProvider.overrideWithValue(
          () => DateTime(
            2026,
            12,
            19,
            10,
          ).add(tester.binding.clock.now().difference(zero)),
        ),
      ],
    );
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp.router(
          theme: AppTheme.dark,
          locale: const Locale('es'),
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          routerConfig: container.read(routerProvider),
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: TextScaler.linear(textScale)),
            child: TimerHost(child: child!),
          ),
        ),
      ),
    );
    await settle(tester);
  }

  Future<void> unmount(WidgetTester tester) async {
    container.read(habitTimerProvider.notifier).discard();
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
  }

  Future<Map<String, int>> logs(WidgetTester tester) async =>
      (await tester.runAsync(() async {
        return {
          for (final l in await db.select(db.habitLogs).get())
            '${l.habitId}/${l.day}': l.value,
        };
      }))!;

  testWidgets('de la card al resumen: cuenta, pausa, ±5 y registra', (
    tester,
  ) async {
    final id = (await tester.runAsync(() async {
      final id = await newHabit('Meditar');
      await db.habitsDao.setValue(id, '2026-12-19', 30);
      return id;
    }))!;
    await pumpApp(tester);
    await tester.tap(find.byTooltip('Abrir temporizador'));
    await settle(tester);

    expect(find.text('Hoy: 30m / 45m'), findsOneWidget);
    expect(find.text('15:00'), findsOneWidget); // lo que falta
    await tester.tap(find.byTooltip('Agregar 5 minutos'));
    await settle(tester);
    expect(find.text('20:00'), findsOneWidget);
    await tester.tap(find.byTooltip('Quitar 5 minutos'));
    await settle(tester);

    await tester.tap(find.byTooltip('Iniciar'));
    await tester.pump();
    expect(wakelock, [true]);
    await tester.pump(const Duration(minutes: 5));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.textContaining(RegExp('^(09:59|10:00)')), findsOneWidget);
    expect(find.textContaining('Termina a las'), findsOneWidget);

    await tester.tap(find.byTooltip('Pausar'));
    await settle(tester);
    expect(find.text('En pausa'), findsOneWidget);
    expect(wakelock, [true, false]);
    await tester.pump(const Duration(hours: 2));
    expect(find.textContaining(RegExp('^(09:59|10:00)')), findsOneWidget);

    await tester.tap(find.byTooltip('Reanudar'));
    await tester.pump();
    await tester.pump(const Duration(minutes: 10, seconds: 1));
    await settle(tester);
    // Cumplir la meta evalúa medallas como siempre: primer día perfecto.
    await tester.pump(const Duration(seconds: 1));
    await settle(tester);
    await tester.tap(find.text('Seguir'));
    await settle(tester);
    expect(find.text('+15m a Meditar'), findsOneWidget);
    expect(find.text('Meta cumplida 🎉'), findsOneWidget);
    expect(await logs(tester), {'$id/2026-12-19': 45});
    expect(wakelock.last, isFalse);

    await tester.tap(find.text('Listo'));
    await settle(tester);
    expect(find.text('Diario · 45m/45m'), findsOneWidget);
    expect(container.read(timerResultProvider), isNull);
    await unmount(tester);
  });

  testWidgets('salir corriendo: segundo plano, banner y registrar', (
    tester,
  ) async {
    final id = (await tester.runAsync(() => newHabit('Meditar')))!;
    await pumpApp(tester);
    await tester.tap(find.byTooltip('Abrir temporizador'));
    await settle(tester);
    await tester.tap(find.byTooltip('Iniciar'));
    await settle(tester);
    await tester.pump(const Duration(minutes: 12));

    await tester.tap(find.byType(BackButton));
    await settle(tester);
    expect(find.text('El temporizador sigue corriendo'), findsOneWidget);
    expect(find.text('Registrar 12m'), findsOneWidget);
    await tester.tap(find.text('Seguir en segundo plano'));
    await settle(tester);
    expect(wakelock.last, isFalse);
    final banner = find.byType(TimerBanner);
    expect(banner, findsOneWidget);
    expect(
      find.descendant(of: banner, matching: find.textContaining('32:5')),
      findsOneWidget,
    );

    await tester.tap(
      find.descendant(of: banner, matching: find.text('Meditar')),
    );
    await settle(tester);
    expect(find.text('Terminar'), findsOneWidget);
    await tester.tap(find.byType(BackButton));
    await settle(tester);
    await tester.tap(find.text('Registrar 12m'));
    await settle(tester);
    await tester.pump(const Duration(milliseconds: 600));
    await settle(tester);
    expect(find.text('+12m a Meditar'), findsOneWidget); // aviso
    expect(find.byType(TimerBanner), findsNothing);
    expect(await logs(tester), {'$id/2026-12-19': 12});
    await unmount(tester);
  });

  testWidgets('descartar no registra; en pausa se sale sin preguntar', (
    tester,
  ) async {
    await tester.runAsync(() => newHabit('Meditar'));
    await pumpApp(tester);
    await tester.tap(find.byTooltip('Abrir temporizador'));
    await settle(tester);
    await tester.tap(find.text('Cronómetro'));
    await settle(tester);
    expect(find.text('00:00'), findsOneWidget);
    expect(find.byTooltip('Agregar 5 minutos'), findsNothing);
    await tester.tap(find.byTooltip('Iniciar'));
    await settle(tester);
    await tester.pump(const Duration(minutes: 3));
    await tester.tap(find.byTooltip('Pausar'));
    await settle(tester);
    await tester.tap(find.byType(BackButton));
    await settle(tester);
    expect(find.byType(TimerBanner), findsOneWidget);

    await tester.tap(find.byTooltip('Reanudar'));
    await settle(tester);
    await tester.tap(find.byTooltip('Abrir temporizador'));
    await settle(tester);
    await tester.tap(find.byType(BackButton));
    await settle(tester);
    await tester.tap(find.text('Descartar'));
    await settle(tester);
    expect(find.byType(TimerBanner), findsNothing);
    expect(await logs(tester), isEmpty);
    await unmount(tester);
  });

  testWidgets('otro hábito: registra el anterior y empieza el nuevo', (
    tester,
  ) async {
    final (a, b) = (await tester.runAsync(
      () async => (await newHabit('Meditar'), await newHabit('Correr')),
    ))!;
    await pumpApp(tester);
    container.read(routerProvider).go(AppRoutes.habitTimer(a));
    await settle(tester);
    await tester.tap(find.byTooltip('Iniciar'));
    await settle(tester);
    await tester.pump(const Duration(minutes: 7));

    container.read(routerProvider).go(AppRoutes.habitTimer(b));
    await settle(tester);
    await tester.tap(find.byTooltip('Iniciar'));
    await settle(tester);
    expect(find.text('Ya hay un temporizador'), findsOneWidget);
    await tester.tap(find.text('Registrar y empezar'));
    await settle(tester);
    expect(container.read(habitTimerProvider)!.habitId, b);
    expect(await logs(tester), {'$a/2026-12-19': 7});
    await unmount(tester);
  });

  testWidgets('día pasado: se registra ahí', (tester) async {
    final id = (await tester.runAsync(() => newHabit('Meditar')))!;
    await pumpApp(tester);
    container.read(selectedDayProvider.notifier).select(DateTime(2026, 12, 18));
    await settle(tester);
    await tester.tap(find.byTooltip('Abrir temporizador'));
    await settle(tester);
    expect(find.text('Ayer: 0m / 45m'), findsOneWidget);
    await tester.tap(find.byTooltip('Iniciar'));
    await settle(tester);
    await tester.pump(const Duration(minutes: 2));
    await settle(tester);
    await tester.tap(find.text('Terminar'));
    await settle(tester);
    expect(await logs(tester), {'$id/2026-12-18': 2});
    expect(find.text('+2m a Meditar'), findsOneWidget);
    expect(find.text('Meta cumplida 🎉'), findsNothing);
    await unmount(tester);
  });

  testWidgets('pantalla chica con texto grande: no se desborda', (
    tester,
  ) async {
    scheduler.permission = false;
    await tester.runAsync(() => newHabit('Meditar en la mañana', target: 90));
    await pumpApp(tester, size: const Size(320, 568), textScale: 1.6);
    expect(tester.takeException(), isNull);
    container.read(routerProvider).go(AppRoutes.habitTimer(1));
    await settle(tester);
    expect(find.text('1:30:00'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.ensureVisible(find.byTooltip('Iniciar'));
    await tester.tap(find.byTooltip('Iniciar'));
    await settle(tester);
    expect(
      find.textContaining('Las notificaciones están apagadas'),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
    await unmount(tester);
  });
}
