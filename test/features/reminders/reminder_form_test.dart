import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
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
    // Con una pantalla debajo, para que guardar pueda cerrar el formulario.
    final router = GoRouter(
      initialLocation: '/form',
      routes: [
        GoRoute(
          path: '/',
          builder: (_, _) => const Scaffold(body: Text('lista')),
          routes: [
            GoRoute(path: 'form', builder: (_, _) => const HabitFormScreen()),
          ],
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          todayProvider.overrideWithValue(DateTime(2026, 12, 19)),
          sharedPreferencesProvider.overrideWithValue(prefs),
          reminderSchedulerProvider.overrideWithValue(scheduler),
        ],
        child: MaterialApp.router(
          locale: const Locale('es'),
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          routerConfig: router,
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

  testWidgets('mensaje: solo con recordatorio activo, máximo 80, se guarda', (
    tester,
  ) async {
    await pumpForm(tester);
    final field = find.widgetWithText(
      TextFormField,
      'Mensaje del recordatorio (opcional)',
    );
    expect(field, findsNothing);

    await tester.tap(find.text('Recordatorio'));
    await tester.pumpAndSettle();
    await acceptTimePicker(tester);
    expect(field, findsOneWidget);

    await tester.enterText(field, 'a' * 100);
    await tester.pump();
    expect(find.text('a' * 80), findsOneWidget);

    await tester.enterText(field, '  ¿Ya fuiste al gym, papu? 💪 ');
    await tester.enterText(find.byType(TextFormField).first, 'Gym');
    await tester.pump();
    await tester.tap(find.text('Guardar'));
    await tester.pumpAndSettle();
    expect(find.text('lista'), findsOneWidget);

    final habit = await tester.runAsync(() => db.select(db.habits).getSingle());
    expect(habit!.reminderMessage, '¿Ya fuiste al gym, papu? 💪');
    expect(habit.reminderEnabled, isTrue);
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

  testWidgets('momento del día: 2x2 con chips del mismo ancho', (tester) async {
    await pumpForm(tester);
    Rect chip(String label) => tester.getRect(
      find.ancestor(of: find.text(label), matching: find.byType(InkWell)).first,
    );
    final chips = [
      for (final t in ['Mañana', 'Tarde', 'Noche', 'Cualquier hora']) chip(t),
    ];
    expect(chips.map((r) => r.size).toSet(), hasLength(1));
    expect(chips[0].top, chips[1].top);
    expect(chips[2].top, chips[3].top);
    expect(chips[0].left, chips[2].left);
    expect(chips[2].top, greaterThan(chips[0].bottom));
    await unmount(tester);
  });
}
