import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:momentum/core/database/app_database.dart';
import 'package:momentum/core/database/database_providers.dart';
import 'package:momentum/core/theme/app_theme.dart';
import 'package:momentum/features/habits/data/tables.dart';
import 'package:momentum/features/habits/presentation/providers/habits_controller.dart';
import 'package:momentum/features/habits/presentation/widgets/habit_heatmap.dart';
import 'package:momentum/features/stats/domain/stats_report.dart';
import 'package:momentum/features/stats/presentation/providers/stats_providers.dart';
import 'package:momentum/features/stats/presentation/screens/stats_screen.dart';
import 'package:momentum/features/stats/presentation/widgets/stats_bar_chart.dart';
import 'package:momentum/features/stats/presentation/widgets/stats_cards.dart';
import 'package:momentum/l10n/app_localizations.dart';
import 'package:momentum/shared/utils/day_key.dart';

void main() {
  late AppDatabase db;
  final today = DateTime(2026, 12, 19); // sábado

  setUp(() => db = AppDatabase(NativeDatabase.memory()));
  tearDown(() => db.close());

  Future<int> newHabit(String name, {int createdDay = 1}) =>
      db.habitsDao.createHabit(
        HabitsCompanion.insert(
          name: name,
          color: 0xFF3D8BFF,
          icon: 'read',
          type: HabitType.check,
          period: HabitPeriod.daily,
          createdAt: Value(DateTime(2026, 12, createdDay)),
        ),
      );

  Future<void> mark(int id, int day) => db.habitsDao.setValue(
    id,
    dayKey(DateTime(2026, 12, day)),
    1,
    now: DateTime(2026, 12, day, 8, 15),
  );

  Future<void> settle(WidgetTester tester) async {
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    await tester.pumpAndSettle();
  }

  Future<void> pump(WidgetTester tester, {double textScale = 1}) async {
    // Alto, para que la lista construya todas las cards.
    tester.view.physicalSize = const Size(402, 2600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          todayProvider.overrideWithValue(today),
        ],
        child: MaterialApp(
          theme: AppTheme.dark,
          locale: const Locale('es'),
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: TextScaler.linear(textScale)),
            child: child!,
          ),
          home: const StatsScreen(),
        ),
      ),
    );
    await settle(tester);
  }

  Future<void> unmount(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(Duration.zero);
  }

  Finder inCard(Type card, String text) =>
      find.descendant(of: find.byType(card), matching: find.text(text));

  /// "Leer" hecho del 1 al 18; "Correr" (desde el 13), solo el 13 y el 14.
  Future<void> seed(WidgetTester tester) => tester.runAsync(() async {
    final read = await newHabit('Leer');
    final run = await newHabit('Correr', createdDay: 13);
    for (var d = 1; d <= 18; d++) {
      await mark(read, d);
    }
    await mark(run, 13);
    await mark(run, 14);
  });

  testWidgets('sin hábitos: EmptyState con botón para crear', (tester) async {
    await pump(tester);
    expect(find.text('Aún no tienes hábitos'), findsOneWidget);
    expect(find.byType(FilledButton), findsOneWidget);
    expect(find.byType(CompletionCard), findsNothing);
    await unmount(tester);
  });

  testWidgets('cards con todos, y al cambiar periodo y filtro', (tester) async {
    await seed(tester);
    await pump(tester);

    // 28 días: 18 + 2 cumplidas de 18 + 6. Antes no había hábitos.
    expect(inCard(CompletionCard, '83%'), findsOneWidget);
    expect(find.text('20 cumplidas'), findsOneWidget);
    expect(find.text('4 no cumplidas'), findsOneWidget);
    expect(find.text('Sin datos del periodo anterior'), findsOneWidget);
    // Global: 14 días seguidos hasta el 14; del 15 al 18 faltó Correr.
    expect(find.text('Te faltan 14 días para tu récord'), findsOneWidget);
    expect(find.text('Día más difícil'), findsOneWidget);
    expect(find.text('Hora pico'), findsOneWidget);
    expect(find.byType(StatsBarChart), findsNWidgets(2));
    expect(find.text('Resumen del año'), findsOneWidget);
    expect(find.byType(HabitHeatmap), findsNWidgets(2));

    await tester.tap(find.text('7 días'));
    await settle(tester);
    // 13–18: 6 + 2 de 12; la semana anterior, 100%.
    expect(inCard(CompletionCard, '67%'), findsOneWidget);
    expect(inCard(CompletionCard, '↓ 33%'), findsOneWidget);

    // El primero es el chip; el otro, su bloque del resumen del año.
    await tester.tap(find.text('Correr').first);
    await settle(tester);
    expect(inCard(CompletionCard, '33%'), findsOneWidget);
    expect(find.byType(HabitHeatmap), findsOneWidget);
    expect(
      tester.widget<CompletionCard>(find.byType(CompletionCard)).color,
      const Color(0xFF3D8BFF),
    );
    expect(
      find.text(
        'Registra unos días más y aquí verás a qué hora sueles cumplir.',
      ),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
    await unmount(tester);
  });

  testWidgets('con texto grande no se desborda', (tester) async {
    await seed(tester);
    await pump(tester, textScale: 1.6);
    expect(tester.takeException(), isNull);
    await unmount(tester);
  });

  testWidgets('el informe no se recalcula en cada rebuild', (tester) async {
    await seed(tester);
    await pump(tester);
    final container = ProviderScope.containerOf(
      tester.element(find.byType(StatsScreen)),
    );
    StatsReport read() => container.read(statsReportProvider).requireValue;

    final before = read();
    tester.element(find.byType(StatsScreen)).markNeedsBuild();
    await tester.pump();
    expect(read(), same(before));

    container.read(statsSelectionProvider.notifier).setPeriod(StatsPeriod.week);
    expect(read(), isNot(same(before)));
    await unmount(tester);
  });
}
