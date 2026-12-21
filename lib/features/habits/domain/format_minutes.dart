/// Formatea minutos como "45m", "1h", "2h 45m". Negativos cuentan como 0.
String formatMinutes(int minutes) {
  final total = minutes < 0 ? 0 : minutes;
  final h = total ~/ 60;
  final m = total % 60;
  if (h == 0) return '${m}m';
  if (m == 0) return '${h}h';
  return '${h}h ${m}m';
}
