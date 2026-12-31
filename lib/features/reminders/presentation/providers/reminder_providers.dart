import 'dart:ui' show Locale, PlatformDispatcher;

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../../core/database/app_database.dart';
import '../../../../core/providers/providers.dart';
import '../../../../l10n/app_localizations.dart';
import '../../../habits/presentation/providers/habits_controller.dart';
import '../../../settings/presentation/providers/settings_controller.dart';
import '../../../timer/presentation/providers/timer_providers.dart';
import '../../data/local_notifications_scheduler.dart';
import '../../data/reminder_scheduler.dart';
import '../../domain/reminder_plan.dart';
import '../reminder_messages.dart';

/// Payload de las notificaciones: tocarla abre la lista de hábitos.
const String reminderPayload = 'habits';

/// Todo lo que decide qué recordatorios hay.
class ReminderInputs {
  final List<Habit> habits;
  final Map<int, int> todayValues;
  final Map<int, int> weekValues;

  /// Pausa global (Ajustes → Notificaciones).
  final bool paused;

  /// Lugares del tope de iOS que ocupa el temporizador (0 o 1).
  final int reserved;

  const ReminderInputs({
    required this.habits,
    required this.todayValues,
    required this.weekValues,
    this.paused = false,
    this.reserved = 0,
  });
}

/// Programa los recordatorios: borra los pendientes y vuelve a programar los
/// de los próximos días que quepan en el tope de iOS (ver [planReminders]).
/// Así, al cumplir una meta se van los de hoy y quedan los de mañana en
/// adelante, sin llevar cuentas de ids.
class ReminderService {
  final ReminderScheduler _scheduler;
  final AppLocalizations Function() _l10n;
  final DateTime Function() _now;

  ReminderService(
    this._scheduler, {
    required this._l10n,
    DateTime Function()? now,
  }) : _now = now ?? DateTime.now;

  /// Reprograma todo para [inputs] y regresa lo que quedó programado.
  Future<List<PlannedReminder>> reschedule(
    ReminderInputs inputs, {
    DateTime? now,
  }) async {
    await _scheduler.cancelAll();
    if (inputs.paused) return const [];

    final plan = planReminders(
      habits: inputs.habits,
      todayValues: inputs.todayValues,
      weekValues: inputs.weekValues,
      now: now ?? _now(),
      limit: maxPendingReminders - inputs.reserved,
    );
    final l = _l10n();
    for (final (i, r) in plan.indexed) {
      final text = reminderText(l, r);
      await _scheduler.schedule(
        id: i + 1,
        at: r.at,
        title: text.title,
        body: text.body,
        payload: reminderPayload,
      );
    }
    return plan;
  }

  Future<void>? _initialized;

  /// Configura el plugin (una vez, al arrancar la app). Las
  /// reprogramaciones pedidas antes esperan a que termine.
  Future<void> init({
    required String channelName,
    required String timerChannelName,
    required void Function(String? payload) onTap,
  }) => _initialized ??= _scheduler.init(
    channelName: channelName,
    timerChannelName: timerChannelName,
    onTap: onTap,
  );

  /// Termina cuando el plugin está listo (de inmediato si no se inició).
  Future<void> get ready => _initialized ?? Future.value();

  // --- Cola: los cambios llegan seguidos (cada +1 en un hábito); se
  // reprograma uno a la vez y siempre con lo más reciente.
  ReminderInputs? _latest;
  ReminderInputs? _pending;
  Future<void>? _running;

  /// Pide una reprogramación con [inputs] (o con los últimos conocidos,
  /// p. ej. al volver la app a primer plano).
  void request([ReminderInputs? inputs]) {
    final next = inputs ?? _latest;
    if (next == null) return;
    _latest = next;
    _pending = next;
    _running ??= _drain();
  }

  /// Termina cuando no queda nada pendiente (útil en tests).
  Future<void> get idle => _running ?? Future.value();

  Future<void> _drain() async {
    try {
      try {
        await _initialized;
      } catch (e) {
        debugPrint('No se pudo iniciar el plugin de notificaciones: $e');
        return;
      }
      while (_pending != null) {
        final inputs = _pending!;
        _pending = null;
        try {
          await reschedule(inputs);
        } catch (e, st) {
          debugPrint('No se pudieron programar los recordatorios: $e\n$st');
        }
      }
    } finally {
      _running = null;
    }
  }

  Future<bool> requestPermission() => _scheduler.requestPermission();

  Future<void> openSettings() => _scheduler.openSettings();
}

final reminderSchedulerProvider = Provider<ReminderScheduler>(
  (ref) => LocalNotificationsScheduler(),
);

/// Textos de las notificaciones en el idioma de la app (o del sistema).
AppLocalizations reminderLocalizations(String? languageCode) {
  final code = languageCode ?? PlatformDispatcher.instance.locale.languageCode;
  final supported = AppLocalizations.supportedLocales.map(
    (l) => l.languageCode,
  );
  return lookupAppLocalizations(Locale(supported.contains(code) ? code : 'es'));
}

final reminderServiceProvider = Provider<ReminderService>(
  (ref) => ReminderService(
    ref.watch(reminderSchedulerProvider),
    l10n: () => reminderLocalizations(
      ref.read(settingsControllerProvider).languageCode,
    ),
  ),
);

/// Pausa global de recordatorios (Ajustes → Notificaciones).
class RemindersPausedController extends Notifier<bool> {
  static const _key = 'reminders_paused';

  SharedPreferences get _prefs => ref.read(sharedPreferencesProvider);

  @override
  bool build() => _prefs.getBool(_key) ?? false;

  Future<void> setPaused(bool paused) async {
    state = paused;
    await _prefs.setBool(_key, paused);
  }
}

final remindersPausedProvider =
    NotifierProvider<RemindersPausedController, bool>(
      RemindersPausedController.new,
    );

/// Datos actuales para programar (null mientras cargan).
final reminderInputsProvider = Provider<ReminderInputs?>((ref) {
  final habits = ref.watch(activeHabitsProvider).value;
  final today = ref.watch(todayValuesProvider).value;
  final week = ref.watch(weekValuesProvider).value;
  if (habits == null || today == null || week == null) return null;
  return ReminderInputs(
    habits: habits,
    todayValues: today,
    weekValues: week,
    paused: ref.watch(remindersPausedProvider),
    reserved: ref.watch(habitTimerProvider.select((t) => t?.endsAt != null))
        ? 1
        : 0,
  );
});

/// Reprograma cada vez que cambian los hábitos (crear, editar, archivar,
/// borrar, importar respaldo), el progreso, el día (todayProvider), la
/// pausa global o el idioma. La app lo escucha desde que arranca.
final reminderSyncProvider = Provider<void>((ref) {
  final inputs = ref.watch(reminderInputsProvider);
  ref.watch(todayProvider);
  ref.watch(settingsControllerProvider.select((s) => s.languageCode));
  if (inputs == null) return;
  ref.read(reminderServiceProvider).request(inputs);
});
