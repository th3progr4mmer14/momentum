import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:momentum/core/database/app_database.dart';
import 'package:momentum/core/database/database_providers.dart';
import 'package:momentum/core/providers/providers.dart';
import 'package:momentum/features/backup/presentation/widgets/backup_reminder_banner.dart';
import 'package:momentum/features/habits/data/tables.dart';
import 'package:momentum/features/habits/presentation/providers/habits_controller.dart';
import 'package:momentum/features/habits/presentation/screens/habits_screen.dart';
import 'package:momentum/l10n/app_localizations.dart';

void main() {
  late AppDatabase db;
  final today = DateTime(2026, 12, 20);

  setUp(() => db = AppDatabase(NativeDatabase.memory()));
  tearDown(() => db.close());

  Future<void> pumpList(WidgetTester tester, Map<String, Object> prefs) async {
    SharedPreferences.setMockInitialValues(prefs);
    final sp = await SharedPreferences.getInstance();
    await tester.runAsync(
      () => db.habitsDao.createHabit(
        HabitsCompanion.insert(
          name: 'Leer',
          color: 0xFF5B8DEF,
          icon: 'read',
          type: HabitType.check,
          period: HabitPeriod.daily,
        ),
      ),
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          todayProvider.overrideWithValue(today),
          sharedPreferencesProvider.overrideWithValue(sp),
        ],
        child: const MaterialApp(
          locale: Locale('es'),
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          home: HabitsScreen(),
        ),
      ),
    );
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    await tester.pumpAndSettle();
  }

  Future<void> unmount(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(Duration.zero);
  }

  String daysAgo(int n) =>
      DateTime(2026, 12, 20 - n, 10).toUtc().toIso8601String();

  testWidgets('nunca respaldado: banner, y "Ocultar por hoy" lo quita', (
    tester,
  ) async {
    await pumpList(tester, {});
    expect(find.text('Aún sin respaldo'), findsOneWidget);
    expect(find.text('Respaldar'), findsOneWidget);
    // Una sola línea.
    expect(
      tester.getSize(find.byType(BackupReminderBanner)).height,
      lessThanOrEqualTo(56),
    );

    await tester.tap(find.byTooltip('Ocultar por hoy'));
    await tester.pumpAndSettle();
    expect(find.text('Aún sin respaldo'), findsNothing);

    final sp = await SharedPreferences.getInstance();
    expect(sp.getString('backup_reminder_dismissed_on'), isNotNull);
    await unmount(tester);
  });

  testWidgets('respaldo de hace 3 días: sin banner', (tester) async {
    await pumpList(tester, {'backup_last_at': daysAgo(3)});
    expect(find.text('Leer'), findsOneWidget);
    expect(find.text('Respaldar'), findsNothing);
    await unmount(tester);
  });

  testWidgets('respaldo de hace 8 días: "8 días sin respaldar"', (
    tester,
  ) async {
    await pumpList(tester, {'backup_last_at': daysAgo(8)});
    expect(find.text('8 días sin respaldar'), findsOneWidget);
    await unmount(tester);
  });
}
