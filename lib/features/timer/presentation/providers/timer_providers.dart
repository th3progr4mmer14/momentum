import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

import '../../../../core/database/app_database.dart';
import '../../../../core/database/database_providers.dart';
import '../../../../core/providers/providers.dart';
import '../../../../l10n/app_localizations.dart';
import '../../../../shared/utils/day_key.dart';
import '../../../habits/data/tables.dart';
import '../../../habits/domain/format_minutes.dart';
import '../../../habits/domain/habit_progress.dart';
import '../../../reminders/data/reminder_scheduler.dart';
import '../../../reminders/presentation/providers/reminder_providers.dart';
import '../../../settings/presentation/providers/settings_controller.dart';
import '../../domain/habit_timer.dart';

const _payloadPrefix = 'timer:';

String timerPayload(int habitId) => '$_payloadPrefix$habitId';

/// Hábito de una notificación del temporizador; null si es otra.
int? timerHabitId(String? payload) =>
    payload != null && payload.startsWith(_payloadPrefix)
    ? int.tryParse(payload.substring(_payloadPrefix.length))
    : null;

/// Hora actual (los tests ponen la suya).
final timerClockProvider = Provider<DateTime Function()>((_) => DateTime.now);

/// Mantiene la pantalla encendida (true) o la libera (false).
final wakelockProvider = Provider<Future<void> Function(bool on)>(
  (_) => (on) async {
    try {
      await WakelockPlus.toggle(enable: on);
    } catch (e) {
      debugPrint('No se pudo cambiar el wakelock: $e');
    }
  },
);

// ---------------------------------------------------------- Notificación

/// Una sola notificación: la de la hora en que termina la cuenta regresiva.
/// Los cambios seguidos se aplican de uno en uno y gana el último.
class TimerNotifications {
  final ReminderScheduler _scheduler;
  final Future<void> Function() _ready;
  final AppLocalizations Function() _l10n;
  final DateTime Function() _now;

  TimerNotifications(
    this._scheduler, {
    required this._ready,
    required this._l10n,
    required this._now,
  });

  HabitTimer? _latest;
  bool _dirty = false;
  Future<void>? _running;

  /// La programa para [timer], o la quita si no hay nada que avisar.
  void sync(HabitTimer? timer) {
    _latest = timer;
    _dirty = true;
    _running ??= _drain();
  }

  /// Termina cuando no queda nada pendiente (útil en tests).
  Future<void> get idle => _running ?? Future.value();

  Future<void> _drain() async {
    try {
      await _ready();
      while (_dirty) {
        _dirty = false;
        final timer = _latest;
        final end = timer?.endsAt;
        if (timer == null || end == null || !end.isAfter(_now())) {
          await _scheduler.cancel(timerNotificationId);
          continue;
        }
        final l = _l10n();
        await _scheduler.schedule(
          id: timerNotificationId,
          // iOS ignora los milisegundos: hacia arriba, para no adelantarse.
          at: DateTime.fromMillisecondsSinceEpoch(
            (end.millisecondsSinceEpoch / 1000).ceil() * 1000,
          ),
          title: l.timerNotificationTitle(timer.habitName),
          body: l.timerNotificationBody(
            formatMinutes(loggedMinutes(timer.duration)),
          ),
          payload: timerPayload(timer.habitId),
          kind: NotificationKind.timer,
        );
      }
    } catch (e, st) {
      debugPrint('No se pudo programar el aviso del temporizador: $e\n$st');
    } finally {
      _running = null;
    }
  }
}

final timerNotificationsProvider = Provider<TimerNotifications>(
  (ref) => TimerNotifications(
    ref.watch(reminderSchedulerProvider),
    ready: () => ref.read(reminderServiceProvider).ready,
    l10n: () => reminderLocalizations(
      ref.read(settingsControllerProvider).languageCode,
    ),
    now: ref.watch(timerClockProvider),
  ),
);

/// false si el usuario negó las notificaciones: no habrá aviso al terminar.
class TimerAlertsAllowed extends Notifier<bool> {
  @override
  bool build() => true;

  Future<void> ask() async {
    try {
      state = await ref.read(reminderServiceProvider).requestPermission();
    } catch (_) {
      // Sin plugin (p. ej. escritorio): no estorbar.
    }
  }
}

final timerAlertsAllowedProvider = NotifierProvider<TimerAlertsAllowed, bool>(
  TimerAlertsAllowed.new,
);

// ------------------------------------------------------------- Resultado

/// Lo que quedó registrado al terminar.
class TimerResult {
  final int habitId;
  final String habitName;
  final int minutes;

  /// La meta del periodo (día o semana) quedó cumplida.
  final bool goalReached;

  const TimerResult({
    required this.habitId,
    required this.habitName,
    required this.minutes,
    required this.goalReached,
  });
}

/// Resultado que aún no se le muestra al usuario.
class TimerResultController extends Notifier<TimerResult?> {
  @override
  TimerResult? build() => null;

  void show(TimerResult result) => state = result;
  void clear() => state = null;
}

final timerResultProvider =
    NotifierProvider<TimerResultController, TimerResult?>(
      TimerResultController.new,
    );

/// Qué pantalla de temporizador está abierta (o por abrirse desde la
/// notificación): ella muestra el resultado y no hace falta el aviso.
class TimerScreenPresence {
  int? habitId;
}

final timerScreenPresenceProvider = Provider((_) => TimerScreenPresence());

// ---------------------------------------------------------- Temporizador

/// El único temporizador activo (null = ninguno). Se guarda en cada cambio.
class HabitTimerController extends Notifier<HabitTimer?> {
  static const _key = 'habit_timer';

  /// Despierta al llegar a cero con la app abierta; no lleva la cuenta.
  Timer? _alarm;
  Future<void>? _ending;

  SharedPreferences get _prefs => ref.read(sharedPreferencesProvider);
  DateTime get _now => ref.read(timerClockProvider)();

  @override
  HabitTimer? build() {
    ref.onDispose(() => _alarm?.cancel());
    final saved = HabitTimer.tryDecode(_prefs.getString(_key));
    if (saved != null) {
      Future.microtask(() {
        if (!ref.mounted) return;
        ref.read(timerNotificationsProvider).sync(saved);
        check();
      });
    }
    return saved;
  }

  void _set(HabitTimer? timer) {
    state = timer;
    if (timer == null) {
      _prefs.remove(_key);
    } else {
      _prefs.setString(_key, timer.encode());
    }
    _arm();
  }

  void _arm() {
    _alarm?.cancel();
    if (state?.endsAt case final end?) {
      _alarm = Timer(end.difference(_now), check);
    }
  }

  void _change(HabitTimer Function(HabitTimer t) change) {
    final timer = state;
    if (timer == null || _ending != null) return;
    if (timer.isOver(_now)) return check();
    _set(change(timer));
    ref.read(timerNotificationsProvider).sync(state);
  }

  /// Inicia uno nuevo. No hace nada si ya hay otro.
  Future<void> start({
    required Habit habit,
    required DateTime day,
    required TimerMode mode,
    required Duration duration,
  }) async {
    if (state != null) return;
    ref.read(timerResultProvider.notifier).clear();
    _set(
      HabitTimer(
        habitId: habit.id,
        habitName: habit.name,
        day: dayKey(day),
        mode: mode,
        duration: duration,
        runningSince: _now,
      ),
    );
    if (mode == TimerMode.countdown) {
      await ref.read(timerAlertsAllowedProvider.notifier).ask();
      if (!ref.mounted) return;
    }
    ref.read(timerNotificationsProvider).sync(state);
  }

  void pause() => _change((t) => t.pause(_now));
  void resume() => _change((t) => t.resume(_now));
  void toggle() => state?.isRunning ?? false ? pause() : resume();
  void adjust(Duration delta) => _change((t) => t.adjust(delta, _now));

  /// Lo quita sin registrar nada.
  void discard() {
    if (state == null || _ending != null) return;
    _set(null);
    ref.read(timerNotificationsProvider).sync(null);
  }

  /// Registra lo que lleva y lo quita.
  Future<void> finish() => _end(_now);

  /// Si la cuenta regresiva ya llegó a cero (quizá con la app cerrada), la
  /// registra; si no, vuelve a esperar.
  void check() {
    final timer = state;
    if (timer == null) return;
    if (!timer.isOver(_now)) return _arm();
    unawaited(_end(timer.endsAt ?? _now, completed: true));
  }

  Future<void> _end(DateTime at, {bool completed = false}) {
    final timer = state;
    if (timer == null) return Future.value();
    return _ending ??= _log(
      timer,
      at,
      completed: completed,
    ).whenComplete(() => _ending = null);
  }

  Future<void> _log(
    HabitTimer timer,
    DateTime at, {
    required bool completed,
  }) async {
    _alarm?.cancel();
    // Acaba de sonar con la app abierta: la notificación pone el sonido, así
    // que se deja llegar. Si terminó hace rato, se quita de la pantalla.
    final justNow =
        completed && _now.difference(at) < const Duration(seconds: 2);
    if (justNow) unawaited(HapticFeedback.vibrate());

    final minutes = loggedMinutes(timer.elapsed(at));
    TimerResult? result;
    try {
      result = await _save(timer, minutes, at);
    } catch (e, st) {
      // Sin registrar: el temporizador se queda para volver a intentarlo.
      debugPrint('No se pudo registrar el temporizador: $e\n$st');
      if (ref.mounted && timer.isRunning && !completed) {
        _set(timer.pause(at));
        ref.read(timerNotificationsProvider).sync(state);
      }
      return;
    }
    if (!ref.mounted) return;
    _set(null);
    if (!justNow) ref.read(timerNotificationsProvider).sync(null);
    if (result != null) ref.read(timerResultProvider.notifier).show(result);
    if (justNow) unawaited(HapticFeedback.heavyImpact());
  }

  /// null si el hábito ya no existe.
  Future<TimerResult?> _save(HabitTimer timer, int minutes, DateTime at) async {
    final dao = ref.read(habitsDaoProvider);
    final habit = (await dao.watchAllHabits().first)
        .where((h) => h.id == timer.habitId)
        .firstOrNull;
    if (habit == null) return null;
    if (minutes > 0) {
      await dao.addProgress(habit.id, timer.day, minutes, now: at);
    }
    final day = parseDayKey(timer.day);
    final weekly = habit.period == HabitPeriod.weekly;
    final logs = await dao
        .watchLogsForHabit(
          habit.id,
          weekly ? dayKey(weekStart(day)) : timer.day,
          weekly ? dayKey(weekEnd(day)) : timer.day,
        )
        .first;
    final total = logs.fold(0, (sum, log) => sum + log.value);
    return TimerResult(
      habitId: habit.id,
      habitName: habit.name,
      minutes: minutes,
      goalReached:
          total >= effectiveTarget(habit.type, habit.period, habit.target),
    );
  }
}

final habitTimerProvider = NotifierProvider<HabitTimerController, HabitTimer?>(
  HabitTimerController.new,
);
