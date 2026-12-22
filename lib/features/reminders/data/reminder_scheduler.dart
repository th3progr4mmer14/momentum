/// Lo que el ReminderService necesita del sistema de notificaciones.
/// En la app es [LocalNotificationsScheduler]; en tests, un fake.
abstract interface class ReminderScheduler {
  /// Configura zona horaria y plugin. [onTap] recibe el payload de la
  /// notificación tocada (también si abrió la app desde cerrada).
  Future<void> init({
    required String channelName,
    required void Function(String? payload) onTap,
  });

  /// Cancela todos los recordatorios pendientes.
  Future<void> cancelAll();

  /// Programa UNA notificación (no se repite) para [at], hora local.
  Future<void> schedule({
    required int id,
    required DateTime at,
    required String title,
    required String body,
    required String payload,
  });

  /// Pide permiso (el sistema solo muestra el diálogo la primera vez).
  /// true si las notificaciones quedan permitidas.
  Future<bool> requestPermission();

  /// Abre los ajustes de notificaciones de la app en el sistema.
  Future<void> openSettings();
}
