import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:momentum/core/database/app_database.dart';
import 'package:momentum/core/database/database_providers.dart';
import 'package:momentum/core/providers/providers.dart';
import 'package:momentum/features/habits/presentation/providers/habits_controller.dart';
import 'package:momentum/features/habits/presentation/screens/habit_form_screen.dart';
import 'package:momentum/features/reminders/presentation/providers/reminder_providers.dart';
import 'package:momentum/l10n/app_localizations.dart';

import 'reminders_test.dart' show FakeScheduler;

void main() {
  late AppDatabase db;
  late FakeScheduler scheduler;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    db = AppDatabase(NativeDatabase.memory());
    scheduler = FakeScheduler();
  });
  tearDown(() => db.close());

  Future<void> pumpForm(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1200, 4000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final prefs = await SharedPreferences.getInstance();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          todayProvider.overrideWithValue(DateTime(2026, 12, 19)),
          sharedPreferencesProvider.overrideWithValue(prefs),
          reminderSchedulerProvider.overrideWithValue(scheduler),
        ],
        child: const MaterialApp(
          locale: Locale('es'),
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          home: HabitFormScreen(),
        ),
      ),
    );
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    await tester.pumpAndSettle();
  }

  /// Desmonta el árbol para que drift cierre sus streams antes de cerrar
  /// la BD (si no, el tearDown se queda esperando).
  Future<void> unmount(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(Duration.zero);
  }

  Future<void> acceptTimePicker(WidgetTester tester) async {
    final ok = MaterialLocalizations.of(
      tester.element(find.byType(HabitFormScreen)),
    ).okButtonLabel;
    await tester.tap(find.text(ok));
    await tester.pumpAndSettle();
  }

  testWidgets('activar: elige hora y pide permiso; negado -> aviso', (
    tester,
  ) async {
    scheduler.permission = false;
    await pumpForm(tester);

    expect(find.text('Recordatorio'), findsOneWidget);
    await tester.tap(find.text('Recordatorio'));
    await tester.pumpAndSettle();

    // Sin horas todavía: abre el selector de hora.
    await acceptTimePicker(tester);

    expect(find.text('Notificaciones desactivadas'), findsOneWidget);
    await tester.tap(find.text('Abrir Ajustes'));
    await tester.pumpAndSettle();
    expect(scheduler.calls, contains('openSettings'));

    expect(find.byType(InputChip), findsOneWidget);
    expect(find.text('Agregar hora'), findsOneWidget);
    await unmount(tester);
  });

  testWidgets('permiso concedido: sin aviso; hasta 5 horas', (tester) async {
    await pumpForm(tester);
    await tester.tap(find.text('Recordatorio'));
    await tester.pumpAndSettle();
    await acceptTimePicker(tester);
    expect(find.text('Notificaciones desactivadas'), findsNothing);

    for (var i = 0; i < 4; i++) {
      await tester.tap(find.text('Agregar hora'));
      await tester.pumpAndSettle();
      await acceptTimePicker(tester);
    }
    expect(find.byType(InputChip), findsNWidgets(5));
    expect(find.text('Agregar hora'), findsNothing);
    expect(find.text('Máximo 5 horas'), findsOneWidget);
    await unmount(tester);
  });
}
