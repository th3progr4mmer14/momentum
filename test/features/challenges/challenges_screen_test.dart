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
import 'package:momentum/core/theme/app_theme.dart';
import 'package:momentum/features/challenges/data/tables.dart';
import 'package:momentum/features/challenges/domain/medals.dart';
import 'package:momentum/features/challenges/presentation/screens/celebration_screen.dart';
import 'package:momentum/features/challenges/presentation/widgets/challenge_cards.dart';
import 'package:momentum/features/challenges/presentation/widgets/medal_art.dart';
import 'package:momentum/features/habits/data/tables.dart';
import 'package:momentum/features/habits/presentation/providers/habits_controller.dart';
import 'package:momentum/l10n/app_localizations.dart';
import 'package:momentum/shared/utils/day_key.dart';

void main() {
  late AppDatabase db;
  late SharedPreferences prefs;
  final today = DateTime(2026, 12, 19);
  DateTime dec(int d) => DateTime(2026, 12, d);

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
    db = AppDatabase(NativeDatabase.memory());
  });
  tearDown(() => db.close());

  Future<int> newHabit(String name, {int created = 1}) =>
      db.habitsDao.createHabit(
        HabitsCompanion.insert(
          name: name,
          color: 0xFF3D8BFF,
          icon: 'read',
          type: HabitType.check,
          period: HabitPeriod.daily,
          createdAt: Value(dec(created)),
        ),
      );

  Future<void> mark(int id, Iterable<int> days) async {
    for (final d in days) {
      await db.habitsDao.setValue(id, dayKey(dec(d)), 1);
    }
  }

  Future<int?> start(int? id, {required int from, required int length}) =>
      db.challengesDao.start(
        habitId: id,
        length: length,
        period: HabitPeriod.daily,
        startDate: dec(from),
      );

  /// Un par de vueltas: evaluar escribe, y eso vuelve a emitir.
  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 3; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 5)),
      );
      await tester.pump(const Duration(milliseconds: 700));
      await tester.pumpAndSettle();
    }
  }

  /// La app completa (barra incluida), en la pestaña Hábitos.
  Future<void> pumpApp(WidgetTester tester, {double textScale = 1}) async {
    tester.view.physicalSize = const Size(402, 2600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          sharedPreferencesProvider.overrideWithValue(prefs),
          todayProvider.overrideWithValue(today),
        ],
        child: Consumer(
          builder: (_, ref, _) => MaterialApp.router(
            theme: AppTheme.dark,
            locale: const Locale('es'),
            supportedLocales: AppLocalizations.supportedLocales,
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            routerConfig: ref.watch(routerProvider),
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(
                context,
              ).copyWith(textScaler: TextScaler.linear(textScale)),
              child: child!,
            ),
          ),
        ),
      ),
    );
    await settle(tester);
  }

  Future<void> unmount(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(Duration.zero);
  }

  bool badgeVisible(WidgetTester tester) =>
      tester.widgetList<Badge>(find.byType(Badge)).any((b) => b.isLabelVisible);

  /// "Leer" 5 días seguidos (14–18) con un reto de 30 desde el 14; "Correr"
  /// solo el 15. Hoy (19) todo pendiente.
  Future<(int, int)> seed() async {
    final read = await newHabit('Leer');
    final run = await newHabit('Correr');
    await mark(read, [14, 15, 16, 17, 18]);
    await mark(run, [15]);
    await start(read, from: 14, length: 30);
    return (read, run);
  }

  testWidgets('pestaña: reto activo, sugerencias, medallas y card', (
    tester,
  ) async {
    await tester.runAsync(seed);
    await pumpApp(tester);

    // Primera vez: aviso discreto, sin celebraciones ni punto.
    expect(
      find.text('Desbloqueaste 2 medallas con tu historial'),
      findsOneWidget,
    );
    expect(find.byType(CelebrationScreen), findsNothing);
    expect(badgeVisible(tester), isFalse);
    expect(find.text('Reto 6/30'), findsOneWidget);

    await tester.tap(find.text('Retos'));
    await settle(tester);
    expect(
      find.text('Te faltan 3 días para la medalla de 3 días'),
      findsOneWidget,
    );
    expect(find.text('Día 6 de 30'), findsOneWidget);
    expect(find.text('Faltan 25 días'), findsOneWidget);
    // Leer ya tiene reto: se sugiere Correr y los días perfectos.
    expect(find.text('Empezar'), findsNWidgets(2));
    expect(find.textContaining('Correr se te ha resistido'), findsOneWidget);
    expect(find.text('Primer hábito'), findsOneWidget);
    expect(find.text('Faltan 94'), findsOneWidget); // 6 de 100 registros

    // El detalle de una medalla.
    await tester.tap(find.text('Primer día perfecto'));
    await settle(tester);
    expect(find.text('Ganada el 15 dic 2026'), findsOneWidget);
    await tester.tapAt(const Offset(200, 100));
    await settle(tester);

    // Empezar una sugerencia.
    await tester.tap(find.text('Empezar').first);
    await settle(tester);
    expect(find.byType(ActiveChallengeCard), findsNWidgets(2));
    expect(tester.takeException(), isNull);
    await unmount(tester);
  });

  testWidgets('último día y última semana en la card', (tester) async {
    await tester.runAsync(() async {
      final read = await newHabit('Leer');
      await mark(read, [17, 18]);
      await start(read, from: 17, length: 3);
      final gym = await db.habitsDao.createHabit(
        HabitsCompanion.insert(
          name: 'Gym',
          color: 0xFF3D8BFF,
          icon: 'gym',
          type: HabitType.check,
          period: HabitPeriod.weekly,
          createdAt: Value(dec(1)),
        ),
      );
      await mark(gym, [9]);
      await db.challengesDao.start(
        habitId: gym,
        length: 2,
        period: HabitPeriod.weekly,
        startDate: dec(7),
      );
    });
    await pumpApp(tester);
    await tester.tap(find.text('Retos'));
    await settle(tester);

    expect(find.text('¡Último día! Cúmplelo hoy'), findsOneWidget);
    expect(find.text('Reto de 3 días'), findsOneWidget);
    expect(find.text('¡Última semana!'), findsOneWidget);
    expect(find.text('Día 3 de 3'), findsNothing);
    expect(find.text('Semana 2 de 2'), findsNothing);
    expect(
      find.descendant(
        of: find.byType(ActiveChallengeCard),
        matching: find.text('Falta 1 día'),
      ),
      findsNothing,
    );
    expect(find.text('Falta 1 semana'), findsNothing);
    // Racha de 2 con hoy pendiente: la medalla se gana hoy, no mañana.
    expect(
      find.text('Te falta 1 día para la medalla de 3 días'),
      findsOneWidget,
    );
    await unmount(tester);
  });

  testWidgets('hero: "mañana ganas" solo con hoy ya cumplido', (tester) async {
    await tester.runAsync(() async {
      await mark(await newHabit('Leer'), [18, 19]);
    });
    await pumpApp(tester);
    await tester.tap(find.text('Retos'));
    await settle(tester);
    expect(find.text('¡Mañana ganas la medalla de 3 días!'), findsOneWidget);
    await unmount(tester);
  });

  testWidgets('nuevo reto: no deja elegir lo que ya tiene uno', (tester) async {
    final (_, run) = (await tester.runAsync(seed))!;
    await pumpApp(tester);
    await tester.tap(find.text('Retos'));
    await settle(tester);

    await tester.tap(find.text('Empezar un reto'));
    await settle(tester);
    final sheet = find.byType(BottomSheet);
    Finder inSheet(String text) =>
        find.descendant(of: sheet, matching: find.text(text));

    expect(inSheet('Los que tienen bandera ya están en un reto.'), findsOne);
    await tester.tap(inSheet('Leer')); // ocupado: no pasa nada
    await tester.tap(inSheet('Correr'));
    await tester.tap(inSheet('Otra'));
    await settle(tester);
    expect(inSheet('14 días'), findsOneWidget);
    await tester.tap(find.byTooltip('Más'));
    await tester.tap(inSheet('Mañana'));
    await settle(tester);
    expect(inSheet('Termina el 3 ene 2027'), findsOneWidget);
    await tester.tap(inSheet('Empezar reto'));
    await settle(tester);

    expect(sheet, findsNothing);
    final all = (await tester.runAsync(() => db.select(db.challenges).get()))!;
    expect(all, hasLength(2));
    expect(all.last.habitId, run);
    expect(all.last.durationDays, 15);
    expect(all.last.startDate, '2026-12-20');
    await unmount(tester);
  });

  testWidgets('abandonar pide confirmación', (tester) async {
    await tester.runAsync(seed);
    await pumpApp(tester);
    await tester.tap(find.text('Retos'));
    await settle(tester);

    await tester.tap(find.byTooltip('Opciones del reto'));
    await settle(tester);
    await tester.tap(find.text('Abandonar reto'));
    await settle(tester);
    expect(find.text('¿Abandonar el reto?'), findsOneWidget);
    await tester.tap(find.widgetWithText(FilledButton, 'Abandonar reto'));
    await settle(tester);
    expect(find.byType(ActiveChallengeCard), findsNothing);
    await unmount(tester);
  });

  testWidgets('reto fallido: punto, aviso amable y reintentar', (tester) async {
    await tester.runAsync(() async {
      final id = await newHabit('Leer');
      await mark(id, [10, 11]);
      await start(id, from: 10, length: 30);
    });
    await pumpApp(tester);
    expect(find.byType(CelebrationScreen), findsNothing);
    expect(badgeVisible(tester), isTrue);

    await tester.tap(find.text('Retos'));
    await settle(tester);
    expect(
      find.text(
        'Tu reto de 30 días con Leer se cortó en el día 3. '
        '¿Lo intentas de nuevo?',
      ),
      findsOneWidget,
    );
    await tester.tap(find.text('Intentar de nuevo'));
    await settle(tester);
    expect(find.byType(FailedChallengeNotice), findsNothing);
    expect(find.text('Día 1 de 30'), findsOneWidget);
    expect(badgeVisible(tester), isFalse);

    await tester.tap(find.text('Historial de retos'));
    await settle(tester);
    expect(find.text('Llegaste a 2/30'), findsOneWidget);
    await unmount(tester);
  });

  testWidgets('celebración: en secuencia, máximo 3, y no se repite', (
    tester,
  ) async {
    final id = (await tester.runAsync(() async {
      await db.challengesDao.evaluate(dec(1)); // historial ya revisado
      final id = await newHabit('Tomar agua', created: 13);
      await mark(id, [13, 14, 15, 16, 17, 18]);
      await start(id, from: 13, length: 7);
      await db.challengesDao.evaluate(dec(18));
      final all = await db.select(db.achievements).get();
      await db.challengesDao.markSeen(all.map((a) => a.key));
      return id;
    }))!;
    await pumpApp(tester);
    expect(find.byType(CelebrationScreen), findsNothing);

    // Se cumple el último día: reto, racha global de 7, de hábito de 7 y
    // primer reto. Son 4: tres pantallas y un aviso.
    await tester.runAsync(() => mark(id, [19]));
    await settle(tester);
    expect(find.text('¡Lo lograste!'), findsOneWidget);
    expect(find.text('7 días seguidos sin fallar Tomar agua'), findsOneWidget);
    expect(find.text('Empezar otro reto'), findsOneWidget);

    Future<List<String>> unseen() async => (await tester.runAsync(() async {
      final all = await db.select(db.achievements).get();
      return [
        for (final a in all)
          if (!a.seen) a.key,
      ];
    }))!;
    expect(await unseen(), hasLength(4), reason: 'se marca al cerrarla');

    await tester.tap(find.text('Seguir'));
    await settle(tester);
    expect(
      tester
          .widget<CelebrationScreen>(find.byType(CelebrationScreen))
          .medal
          .key,
      'streak_7',
    );
    expect(find.text('Empezar otro reto'), findsNothing);
    expect(await unseen(), hasLength(3));

    await tester.tap(find.text('Seguir'));
    await settle(tester);
    await tester.tap(find.text('Seguir'));
    await settle(tester);
    expect(find.byType(CelebrationScreen), findsNothing);
    expect(find.text('Desbloqueaste 1 medalla más'), findsOneWidget);
    expect(await unseen(), isEmpty);
    expect(badgeVisible(tester), isFalse);

    // Reabrir la app no la repite.
    await unmount(tester);
    await pumpApp(tester);
    expect(find.byType(CelebrationScreen), findsNothing);
    final c = (await tester.runAsync(() => db.select(db.challenges).get()))!;
    expect(c.single.status, ChallengeStatus.completed);
    await unmount(tester);
  });

  testWidgets('"Empezar otro reto" abre la hoja en Retos', (tester) async {
    await tester.runAsync(() async {
      await db.challengesDao.evaluate(dec(1));
      final id = await newHabit('Leer', created: 18);
      await mark(id, [18, 19]);
      await start(id, from: 18, length: 2);
    });
    await pumpApp(tester);
    await tester.tap(find.text('Empezar otro reto'));
    await settle(tester);
    while (find.text('Seguir').evaluate().isNotEmpty) {
      await tester.tap(find.text('Seguir'));
      await settle(tester);
    }
    expect(find.text('Nuevo reto'), findsOneWidget);
    await unmount(tester);
  });

  testWidgets('con texto grande no se desborda', (tester) async {
    await tester.runAsync(seed);
    await pumpApp(tester, textScale: 1.6);
    await tester.tap(find.text('Retos'));
    await settle(tester);
    expect(tester.takeException(), isNull);
    await tester.tap(find.text('Empezar un reto'));
    await settle(tester);
    expect(tester.takeException(), isNull);
    await unmount(tester);
  });

  testWidgets('las medallas se pintan en todas sus categorías', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Wrap(
          children: [
            for (final key in [
              'streak_365',
              'habit_streak_7',
              'challenge_global_30',
              'total_1000',
              firstHabitKey,
            ])
              for (final locked in [true, false])
                MedalArt(medal: Medal.parse(key)!, locked: locked, shine: 0.5),
          ],
        ),
      ),
    );
    expect(tester.takeException(), isNull);
  });
}
