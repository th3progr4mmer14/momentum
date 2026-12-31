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
import 'package:momentum/features/challenges/presentation/screens/challenges_screen.dart';
import 'package:momentum/features/challenges/presentation/widgets/medal_grid.dart';
import 'package:momentum/features/habits/data/tables.dart';
import 'package:momentum/features/habits/presentation/widgets/habit_card.dart';
import 'package:momentum/features/stats/presentation/screens/stats_screen.dart';
import 'package:momentum/l10n/app_localizations.dart';
import 'package:momentum/shared/widgets/section_card.dart';

void main() {
  testWidgets('las 4 pestañas abren su pantalla y no hay Drawer', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(402, 874);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final db = AppDatabase(NativeDatabase.memory());

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          sharedPreferencesProvider.overrideWithValue(prefs),
        ],
        child: Consumer(
          builder: (_, ref, _) => MaterialApp.router(
            theme: AppTheme.dark,
            locale: const Locale('es'),
            supportedLocales: AppLocalizations.supportedLocales,
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            routerConfig: ref.watch(routerProvider),
          ),
        ),
      ),
    );
    Future<void> settle() async {
      await tester.runAsync(() => Future<void>.delayed(Duration.zero));
      await tester.pumpAndSettle();
    }

    await settle();
    expect(find.text('Aún no tienes hábitos'), findsOneWidget);
    expect(find.byType(Drawer), findsNothing);

    await tester.tap(find.text('Retos'));
    await settle();
    expect(find.text('Crear mi primer hábito'), findsOneWidget);

    await tester.tap(find.text('Estadísticas'));
    await settle();
    expect(find.text('Crear mi primer hábito'), findsOneWidget);

    await tester.tap(find.text('Ajustes'));
    await settle();
    expect(find.text('Exportar respaldo'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(Duration.zero);
    await tester.runAsync(db.close);
  });

  testWidgets('el final de cada lista queda por encima de la barra', (
    tester,
  ) async {
    // Bajo, para que también Ajustes tenga que deslizarse.
    tester.view.physicalSize = const Size(402, 500);
    tester.view.devicePixelRatio = 1;
    tester.view.padding = const FakeViewPadding(top: 62, bottom: 34);
    tester.view.viewPadding = const FakeViewPadding(top: 62, bottom: 34);
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final db = AppDatabase(NativeDatabase.memory());
    await tester.runAsync(() async {
      for (var i = 0; i < 8; i++) {
        await db.habitsDao.createHabit(
          HabitsCompanion.insert(
            name: 'Hábito $i',
            color: 0xFF3D8BFF,
            icon: 'read',
            type: HabitType.check,
            period: HabitPeriod.daily,
            sortOrder: Value(i),
          ),
        );
      }
      // Sin el aviso de "medallas con tu historial", que taparía la lista.
      await db.challengesDao.evaluate(DateTime.now());
    });
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          sharedPreferencesProvider.overrideWithValue(prefs),
        ],
        child: Consumer(
          builder: (_, ref, _) => MaterialApp.router(
            theme: AppTheme.dark,
            locale: const Locale('es'),
            supportedLocales: AppLocalizations.supportedLocales,
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            routerConfig: ref.watch(routerProvider),
          ),
        ),
      ),
    );
    Future<void> settle() async {
      await tester.runAsync(() => Future<void>.delayed(Duration.zero));
      await tester.pumpAndSettle();
    }

    await settle();
    final barTop = tester.getTopLeft(find.byType(BackdropFilter)).dy;

    await tester.drag(find.byType(ListView), const Offset(0, -3000));
    await settle();
    final last = find.ancestor(
      of: find.text('Hábito 7'),
      matching: find.byType(HabitCard),
    );
    expect(tester.getBottomLeft(last).dy, lessThanOrEqualTo(barTop - 16));

    await tester.tap(find.text('Ajustes'));
    await settle();
    await tester.drag(find.byType(ListView), const Offset(0, -3000));
    await settle();
    expect(
      tester.getBottomLeft(find.text('Importar respaldo')).dy,
      lessThan(barTop),
    );

    await tester.tap(find.text('Estadísticas'));
    await settle();
    // Varias veces: la lista crece conforme construye las gráficas.
    for (var i = 0; i < 4; i++) {
      await tester.drag(
        find.descendant(
          of: find.byType(StatsScreen),
          matching: find.byType(ListView),
        ),
        const Offset(0, -3000),
      );
      await settle();
    }
    final lastBlock = find.ancestor(
      of: find.text('Hábito 7'),
      matching: find.byType(SectionCard),
    );
    expect(tester.getBottomLeft(lastBlock).dy, lessThanOrEqualTo(barTop - 16));

    await tester.tap(find.text('Retos'));
    await settle();
    for (var i = 0; i < 3; i++) {
      await tester.drag(
        find.descendant(
          of: find.byType(ChallengesScreen),
          matching: find.byType(ListView),
        ),
        const Offset(0, -3000),
      );
      await settle();
    }
    expect(
      tester.getBottomLeft(find.byType(MedalGrid)).dy,
      lessThanOrEqualTo(barTop - 16),
    );

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(Duration.zero);
    await tester.runAsync(db.close);
  });
}
