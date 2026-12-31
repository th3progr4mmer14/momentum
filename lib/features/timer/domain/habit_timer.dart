import 'dart:convert';

enum TimerMode { countdown, stopwatch }

/// Paso de los botones −5 / +5.
const Duration timerStep = Duration(minutes: 5);

/// Cuenta regresiva si la meta del día ya está cumplida.
const Duration defaultCountdown = Duration(minutes: 15);

const Duration maxCountdown = Duration(hours: 24);

/// Minutos que se registran: al minuto más cercano, así que 30 s ya cuentan
/// como 1 y menos de eso no registra nada.
int loggedMinutes(Duration elapsed) =>
    elapsed.isNegative ? 0 : (elapsed.inSeconds + 30) ~/ 60;

/// [duration] más [delta], o null si se sale de lo permitido: siempre queda
/// algo por contar después de [elapsed].
Duration? adjustedCountdown(
  Duration duration,
  Duration delta, {
  Duration elapsed = Duration.zero,
}) {
  final next = duration + delta;
  return next <= elapsed || next > maxCountdown ? null : next;
}

/// "12:34" o "1:05:00".
String formatClock(Duration d) {
  final s = d.isNegative ? 0 : d.inSeconds;
  String two(int n) => '$n'.padLeft(2, '0');
  final h = s ~/ 3600;
  final rest = '${two(s ~/ 60 % 60)}:${two(s % 60)}';
  return h > 0 ? '$h:$rest' : rest;
}

/// Un temporizador en marcha o en pausa. No cuenta ticks: guarda cuándo
/// arrancó y lo acumulado, y todo lo demás sale de la hora actual. Por eso
/// sobrevive a que el sistema cierre la app.
class HabitTimer {
  final int habitId;

  /// Copia del nombre, para la notificación.
  final String habitName;

  /// Día ("yyyy-MM-dd") elegido al iniciarlo: ahí se registra, aunque termine
  /// después de medianoche.
  final String day;
  final TimerMode mode;

  /// Lo que dura la cuenta regresiva (sin uso en cronómetro).
  final Duration duration;

  /// Tiempo contado antes de la última pausa.
  final Duration accumulated;

  /// Desde cuándo corre; null = en pausa.
  final DateTime? runningSince;

  const HabitTimer({
    required this.habitId,
    required this.habitName,
    required this.day,
    required this.mode,
    required this.duration,
    this.accumulated = Duration.zero,
    this.runningSince,
  });

  bool get isRunning => runningSince != null;
  bool get isCountdown => mode == TimerMode.countdown;

  Duration elapsed(DateTime now) {
    var total = accumulated;
    if (runningSince case final since? when now.isAfter(since)) {
      total += now.difference(since);
    }
    return isCountdown && total > duration ? duration : total;
  }

  Duration remaining(DateTime now) => duration - elapsed(now);

  /// La cuenta regresiva llegó a cero.
  bool isOver(DateTime now) => isCountdown && remaining(now) <= Duration.zero;

  /// Cuándo llega a cero si no se toca; null en pausa o en cronómetro.
  DateTime? get endsAt => isCountdown && isRunning
      ? runningSince!.add(duration - accumulated)
      : null;

  /// Lo que se lee en pantalla. La regresiva redondea hacia arriba: arranca
  /// en 45:00 y solo dice 00:00 al terminar.
  Duration shown(DateTime now) => isCountdown
      ? Duration(seconds: (remaining(now).inMilliseconds / 1000).ceil())
      : elapsed(now);

  HabitTimer resume(DateTime now) =>
      isRunning ? this : _copy(runningSince: now);

  HabitTimer pause(DateTime now) =>
      isRunning ? _copy(accumulated: elapsed(now)) : this;

  /// ±5 min; igual si no se puede.
  HabitTimer adjust(Duration delta, DateTime now) {
    final next = isCountdown
        ? adjustedCountdown(duration, delta, elapsed: elapsed(now))
        : null;
    return next == null
        ? this
        : _copy(duration: next, runningSince: runningSince);
  }

  HabitTimer _copy({
    Duration? duration,
    Duration? accumulated,
    DateTime? runningSince,
  }) => HabitTimer(
    habitId: habitId,
    habitName: habitName,
    day: day,
    mode: mode,
    duration: duration ?? this.duration,
    accumulated: accumulated ?? this.accumulated,
    runningSince: runningSince,
  );

  String encode() => jsonEncode({
    'habitId': habitId,
    'habitName': habitName,
    'day': day,
    'mode': mode.name,
    'durationMs': duration.inMilliseconds,
    'accumulatedMs': accumulated.inMilliseconds,
    // Instante absoluto: cambiar de zona horaria no altera la cuenta.
    'runningSinceMs': runningSince?.millisecondsSinceEpoch,
  });

  /// null si no hay nada guardado o no se entiende.
  static HabitTimer? tryDecode(String? text) {
    if (text == null) return null;
    try {
      final m = jsonDecode(text) as Map<String, Object?>;
      final since = m['runningSinceMs'] as int?;
      return HabitTimer(
        habitId: m['habitId']! as int,
        habitName: m['habitName']! as String,
        day: m['day']! as String,
        mode: TimerMode.values.byName(m['mode']! as String),
        duration: Duration(milliseconds: m['durationMs']! as int),
        accumulated: Duration(milliseconds: m['accumulatedMs']! as int),
        runningSince: since == null
            ? null
            : DateTime.fromMillisecondsSinceEpoch(since),
      );
    } catch (_) {
      return null;
    }
  }
}
