import 'package:drift/drift.dart' hide isNull;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:momentum/core/database/app_database.dart';
import 'package:momentum/core/database/database_providers.dart';
import 'package:momentum/core/providers/providers.dart';
import 'package:momentum/core/theme/app_colors.dart';
import 'package:momentum/features/habits/data/tables.dart';
import 'package:momentum/features/habits/presentation/habit_style.dart';
import 'package:momentum/features/habits/presentation/providers/habits_controller.dart';
import 'package:momentum/features/habits/presentation/screens/habits_screen.dart';
import 'package:momentum/l10n/app_localizations.dart';
import 'package:momentum/shared/utils/day_key.dart';
import 'package:momentum/shared/widgets/animated_check.dart';
import 'package:momentum/shared/widgets/confetti_burst.dart';
import 'package:momentum/shared/widgets/progress_ring.dart';

void main() {
  late AppDatabase db;
  late SharedPreferences prefs;
  final today = DateTime(2026, 12, 19);

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
    db = AppDatabase(NativeDatabase.memory());
  });

  tearDown(() => db.close());

  Future<void> pumpScreen(WidgetTester tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          sharedPreferencesProvider.overrideWithValue(prefs),
          todayProvider.overrideWithValue(today),
        ],
        child: const MaterialApp(
          locale: Locale('es'),
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          home: HabitsScreen(),
        ),
      ),
    );
  }

  /// Deja que drift y los streams terminen (I/O real) y repinta.
  Future<void> settle(WidgetTester tester) async {
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    await tester.pumpAndSettle();
  }

  /// Desmonta el árbol para que drift cierre sus streams y no queden
  /// timers pendientes al terminar el test.
  Future<void> unmount(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(Duration.zero);
  }

  testWidgets('sin hábitos muestra el estado vacío', (tester) async {
    await pumpScreen(tester);
    await settle(tester);

    expect(find.text('Aún no tienes hábitos'), findsOneWidget);
    expect(find.text('Crear mi primer hábito'), findsOneWidget);

    await unmount(tester);
  });

  testWidgets('hábito tipo count: tocar +1 muestra "1/N"', (tester) async {
    await tester.runAsync(
      () => db.habitsDao.createHabit(
        HabitsCompanion.insert(
          name: 'Agua',
          color: 0xFF5B8DEF,
          icon: 'water',
          type: HabitType.count,
          period: HabitPeriod.daily,
          target: const Value(8),
          unit: const Value('vasos'),
        ),
      ),
    );

    await pumpScreen(tester);
    await settle(tester);

    expect(find.text('Agua'), findsOneWidget);
    expect(find.text('Diario · 0/8 vasos'), findsOneWidget);

    await tester.tap(find.text('+1'));
    await settle(tester);

    expect(find.text('Diario · 1/8 vasos'), findsOneWidget);

    // Y quedó guardado en la BD para hoy.
    final logs = await tester.runAsync(
      () => db.habitsDao.watchLogsBetween(dayKey(today), dayKey(today)).first,
    );
    expect(logs!.single.value, 1);

    await unmount(tester);
  });

  Future<int> createCheck(
    String name, {
    HabitMoment moment = HabitMoment.anyTime,
  }) => db.habitsDao.createHabit(
    HabitsCompanion.insert(
      name: name,
      color: 0xFF5B8DEF,
      icon: 'read',
      type: HabitType.check,
      period: HabitPeriod.daily,
      timeOfDay: Value(moment),
      createdAt: Value(DateTime(2026, 12)),
    ),
  );

  Finder day(int d) => find.byKey(ValueKey('day-2026-12-$d'));

  double ringOf(WidgetTester tester, int d) => tester
      .widget<ProgressRing>(
        find.descendant(of: day(d), matching: find.byType(ProgressRing)),
      )
      .fraction;

  testWidgets('día pasado: registra en ESE día y el anillo lo refleja', (
    tester,
  ) async {
    await tester.runAsync(() async {
      await createCheck('Leer');
      await createCheck('Meditar');
    });
    await pumpScreen(tester);
    await settle(tester);
    expect(find.text('Hoy'), findsOneWidget);

    await tester.tap(day(17)); // hoy es sábado 19
    await settle(tester);
    expect(find.text('Jue, 17 dic'), findsOneWidget);
    expect(ringOf(tester, 17), 0);

    await tester.tap(find.bySemanticsLabel('Marcar como hecho').first);
    await settle(tester);

    final logs = await tester.runAsync(() => db.select(db.habitLogs).get());
    expect(logs!.map((l) => (l.day, l.value)), [('2026-12-17', 1)]);
    expect(ringOf(tester, 17), 0.5);
    expect(ringOf(tester, 19), 0);
    expect(find.text('1 de 2 completados'), findsOneWidget);

    // De regreso a hoy, sigue pendiente.
    await tester.tap(find.text('Volver a hoy'));
    await settle(tester);
    expect(find.text('Hoy'), findsOneWidget);
    expect(find.text('0 de 2 completados'), findsOneWidget);
    await unmount(tester);
  });

  testWidgets('los días futuros no se pueden seleccionar', (tester) async {
    await tester.runAsync(() => createCheck('Leer'));
    await pumpScreen(tester);
    await settle(tester);

    await tester.tap(day(20));
    await settle(tester);
    expect(find.text('Hoy'), findsOneWidget);
    expect(find.text('Volver a hoy'), findsNothing);
    await unmount(tester);
  });

  testWidgets('completar todo: racha global y confeti; solo una vez', (
    tester,
  ) async {
    await tester.runAsync(() async {
      final a = await createCheck('Leer');
      final b = await createCheck('Meditar');
      for (final id in [a, b]) {
        await db.habitsDao.setValue(id, '2026-12-18', 1);
      }
    });
    await pumpScreen(tester);
    await settle(tester);
    Finder streak(String n) => find.descendant(
      of: find.byKey(const ValueKey('global-streak')),
      matching: find.text(n),
    );
    bool celebrating() =>
        tester.state<ConfettiBurstState>(find.byType(ConfettiBurst)).isPlaying;
    Future<void> tapFirst() async {
      await tester.tap(find.bySemanticsLabel('Marcar como hecho').first);
      await tester.runAsync(() => Future<void>.delayed(Duration.zero));
      await tester.pump();
    }

    expect(streak('1'), findsOneWidget); // ayer

    await tapFirst();
    expect(celebrating(), isFalse);
    await settle(tester);

    await tapFirst();
    expect(celebrating(), isTrue);
    await settle(tester);
    expect(celebrating(), isFalse);
    expect(streak('2'), findsOneWidget);
    expect(find.text('Día completo, bien hecho'), findsOneWidget);
    await unmount(tester);
  });

  testWidgets('secciones por momento del día, colapsables', (tester) async {
    await tester.runAsync(() async {
      await createCheck('Leer', moment: HabitMoment.evening);
      await createCheck('Correr', moment: HabitMoment.morning);
    });
    await pumpScreen(tester);
    await settle(tester);

    expect(find.text('Tarde'), findsNothing); // vacía: no se muestra
    expect(
      tester.getTopLeft(find.text('Mañana')).dy,
      lessThan(tester.getTopLeft(find.text('Noche')).dy),
    );

    await tester.tap(find.text('Mañana'));
    await settle(tester);
    expect(find.text('Correr'), findsNothing);
    expect(find.text('Leer'), findsOneWidget);
    expect(prefs.getStringList('habits_collapsed_moments'), ['morning']);
    await unmount(tester);
  });

  testWidgets('contador cumplido: palomita, tap no suma, long-press ajusta', (
    tester,
  ) async {
    final id = await tester.runAsync(
      () => db.habitsDao.createHabit(
        HabitsCompanion.insert(
          name: 'Agua',
          color: 0xFFFFC22E,
          icon: 'water',
          type: HabitType.count,
          period: HabitPeriod.daily,
          target: const Value(2),
        ),
      ),
    );
    await tester.runAsync(() => db.habitsDao.setValue(id!, dayKey(today), 1));
    await pumpScreen(tester);
    await settle(tester);

    await tester.tap(find.text('+1'));
    await settle(tester);
    expect(find.text('+1'), findsNothing);
    final button = find.byWidgetPredicate(
      (w) => w is ProgressRing && w.size == 56,
    );
    expect(
      tester
          .widget<AnimatedCheck>(
            find.descendant(of: button, matching: find.byType(AnimatedCheck)),
          )
          .checked,
      isTrue,
    );

    // Ni suma ni abre el hábito (aquí no hay router: navegar tronaría).
    await tester.tap(button);
    await settle(tester);
    expect(tester.takeException(), isNull);
    expect(find.text('Diario · 2/2'), findsOneWidget);

    await tester.longPress(button);
    await settle(tester);
    expect(find.text('Progreso de hoy'), findsOneWidget);
    await unmount(tester);
  });

  test('los días sin cumplir se distinguen en los 12 colores', () {
    for (final color in habitColors) {
      expect(
        contrastRatio(visibleOn(color, AppColors.ink), color),
        greaterThanOrEqualTo(3),
        reason: '$color',
      );
    }
  });
}
