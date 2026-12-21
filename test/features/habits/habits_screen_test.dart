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
import 'package:momentum/features/habits/presentation/screens/habits_screen.dart';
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

  testWidgets('hábito tipo count: tocar +1 muestra "1 / N"', (tester) async {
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
    expect(find.text('0 / 8 vasos'), findsOneWidget);

    await tester.tap(find.text('+1'));
    await settle(tester);

    expect(find.text('1 / 8 vasos'), findsOneWidget);

    // Y quedó guardado en la BD para hoy.
    final logs = await tester.runAsync(
      () => db.habitsDao.watchLogsBetween(dayKey(today), dayKey(today)).first,
    );
    expect(logs!.single.value, 1);

    await unmount(tester);
  });
}
