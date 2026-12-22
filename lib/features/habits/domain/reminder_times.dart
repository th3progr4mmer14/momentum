import 'dart:convert';

/// Máximo de horas de recordatorio por hábito.
const int maxReminderTimes = 5;

/// Una hora del día ("HH:mm") a la que se recuerda un hábito.
class ReminderTime implements Comparable<ReminderTime> {
  final int hour;
  final int minute;

  const ReminderTime(this.hour, this.minute)
    : assert(hour >= 0 && hour < 24),
      assert(minute >= 0 && minute < 60);

  /// "08:05" -> ReminderTime(8, 5). null si el texto no es una hora válida.
  static ReminderTime? tryParse(String text) {
    final m = RegExp(r'^(\d{2}):(\d{2})$').firstMatch(text);
    if (m == null) return null;
    final h = int.parse(m.group(1)!);
    final min = int.parse(m.group(2)!);
    if (h > 23 || min > 59) return null;
    return ReminderTime(h, min);
  }

  /// Siempre con dos dígitos: "08:05".
  String format() =>
      '${hour.toString().padLeft(2, '0')}:${minute.toString().padLeft(2, '0')}';

  int get minutesOfDay => hour * 60 + minute;

  @override
  int compareTo(ReminderTime other) => minutesOfDay - other.minutesOfDay;

  @override
  bool operator ==(Object other) =>
      other is ReminderTime && other.hour == hour && other.minute == minute;

  @override
  int get hashCode => minutesOfDay;

  @override
  String toString() => format();
}

/// Ordena, quita repetidas y deja como máximo [maxReminderTimes].
List<ReminderTime> normalizeReminderTimes(Iterable<ReminderTime> times) {
  final sorted = times.toSet().toList()..sort();
  return sorted.take(maxReminderTimes).toList();
}

/// Texto de la columna -> horas. Tolera texto dañado (regresa lo que pueda
/// leer) para que un valor raro nunca tumbe la app.
List<ReminderTime> decodeReminderTimes(String raw) {
  try {
    final list = jsonDecode(raw);
    if (list is! List) return const [];
    return normalizeReminderTimes(
      list.whereType<String>().map(ReminderTime.tryParse).nonNulls,
    );
  } on FormatException {
    return const [];
  }
}

/// Horas -> texto de la columna: '["08:00","20:30"]'.
String encodeReminderTimes(Iterable<ReminderTime> times) =>
    jsonEncode([for (final t in normalizeReminderTimes(times)) t.format()]);

/// Máximo de caracteres del mensaje propio de un recordatorio.
const int maxReminderMessageLength = 80;

/// Mensaje sin espacios sobrantes; null si está vacío (= usar el genérico).
String? normalizeReminderMessage(String? text) {
  final t = text?.trim() ?? '';
  return t.isEmpty ? null : t;
}
