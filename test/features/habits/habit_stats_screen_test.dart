import 'package:drift/drift.dart' hide isNull;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:momentum/core/database/app_database.dart';
import 'package:momentum/core/database/database_providers.dart';
import 'package:momentum/core/providers/providers.dart';
import 'package:momentum/features/habits/data/tables.dart';
import 'package:momentum/features/habits/presentation/providers/habits_controller.dart';
import 'package:momentum/features/habits/presentation/screens/habit_stats_screen.dart';
import 'package:momentum/features/habits/presentation/screens/habits_screen.dart';
import 'package:momentum/features/habits/presentation/widgets/habit_heatmap.dart';
import 'package:momentum/l10n/app_localizations.dart';
import 'package:momentum/shared/utils/day_key.dart';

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

  Future<void> pump(WidgetTester tester, Widget home) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          sharedPreferencesProvider.overrideWithValue(prefs),
          todayProvider.overrideWithValue(today),
        ],
        child: MaterialApp(
          locale: const Locale('es'),
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          home: home,
        ),
      ),
    );
  }

  Future<void> settle(WidgetTester tester) async {
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    await tester.pumpAndSettle();
  }

  Future<void> unmount(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(Duration.zero);
  }

  /// "Leer": check diario creado el 10 dic, hecho del 15 al 18 (hoy no).
  Future<void> seed(WidgetTester tester) async {
    await tester.runAsync(() async {
      final id = await db.habitsDao.createHabit(
        HabitsCompanion.insert(
          name: 'Leer',
          color: 0xFF5B8DEF,
          icon: 'read',
          type: HabitType.check,
          period: HabitPeriod.daily,
          createdAt: Value(DateTime(2026, 12, 10)),
        ),
      );
      for (var d = 15; d <= 18; d++) {
        await db.habitsDao.setValue(id, dayKey(DateTime(2026, 12, d)), 1);
      }
    });
  }

  testWidgets('resumen del año: nombre, % y heatmap por hábito', (
    tester,
  ) async {
    await seed(tester);
    await pump(tester, const HabitStatsScreen());
    await settle(tester);

    expect(find.text('Resumen del año'), findsOneWidget);
    expect(find.text('2026'), findsOneWidget);
    expect(find.text('Leer'), findsOneWidget);
    // 10–18 dic transcurridos (hoy aún no cuenta), 4 cumplidos: 44%.
    expect(find.text('44%'), findsOneWidget);
    expect(find.byType(HabitHeatmap), findsOneWidget);

    // Solo hay datos de 2026: no se puede ir a otro año.
    final next = tester.widget<IconButton>(
      find.widgetWithIcon(IconButton, Icons.chevron_right),
    );
    final prev = tester.widget<IconButton>(
      find.widgetWithIcon(IconButton, Icons.chevron_left),
    );
    expect(next.onPressed, isNull);
    expect(prev.onPressed, isNull);

    await unmount(tester);
  });

  testWidgets('la card de la lista muestra "🔥 N" con la racha actual', (
    tester,
  ) async {
    await seed(tester);
    await pump(tester, const HabitsScreen());
    await settle(tester);

    expect(find.text('🔥 4'), findsOneWidget);
    expect(find.byTooltip('Resumen del año'), findsOneWidget);

    await unmount(tester);
  });

  test('columnas del heatmap', () {
    // 2026: el 1 de enero es jueves y el 31 de diciembre también.
    expect(heatmapColumnOf(DateTime(2026, 1, 1)), 0);
    expect(heatmapColumnOf(DateTime(2026, 1, 5)), 1); // primer lunes
    expect(heatmapColumns(2026), 53);
    // 2024 empieza en lunes y es bisiesto: 31 dic cae en martes.
    expect(heatmapColumns(2024), 53);
    // 2028 empieza en sábado y es bisiesto: el 31 dic es domingo -> 53.
    expect(heatmapColumns(2028), 53);
    // 2040: bisiesto que empieza en domingo (sola su semana) y termina en
    // lunes -> 54 columnas.
    expect(heatmapColumns(2040), 54);
  });
}
