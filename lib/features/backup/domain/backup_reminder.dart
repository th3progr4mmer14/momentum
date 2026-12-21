/// Días sin respaldar a partir de los cuales se muestra el recordatorio
/// (se muestra cuando han pasado MÁS de estos días).
const int backupReminderDays = 7;

DateTime _dateOnlyUtc(DateTime d) => DateTime.utc(d.year, d.month, d.day);

/// Días de calendario entre el último respaldo y hoy (0 = hoy).
/// null si nunca se ha respaldado.
int? daysSinceBackup(DateTime? lastBackup, DateTime today) {
  if (lastBackup == null) return null;
  final last = lastBackup.toLocal();
  final days = _dateOnlyUtc(today).difference(_dateOnlyUtc(last)).inDays;
  return days < 0 ? 0 : days;
}

/// ¿Mostrar el banner de "respalda tus hábitos"?
/// - Nunca se ha respaldado, o el último respaldo tiene más de 7 días.
/// - Y el usuario no lo ocultó hoy ([dismissedOn] es el día en que lo ocultó).
bool shouldShowBackupReminder({
  required DateTime? lastBackup,
  required DateTime today,
  DateTime? dismissedOn,
}) {
  if (dismissedOn != null && _dateOnlyUtc(dismissedOn) == _dateOnlyUtc(today)) {
    return false;
  }
  final days = daysSinceBackup(lastBackup, today);
  return days == null || days > backupReminderDays;
}
