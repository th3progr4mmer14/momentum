/// Id de la notificación del temporizador. Los recordatorios usan 1–64.
const int timerNotificationId = 1000;

enum NotificationKind {
  reminder,

  /// Suena a la hora exacta y, con la app abierta, solo pone el sonido (la
  /// pantalla ya muestra el resultado).
  timer,
}

/// Lo que el ReminderService necesita del sistema de notificaciones.
/// En la app es [LocalNotificationsScheduler]; en tests, un fake.
abstract interface class ReminderScheduler {
  /// Configura zona horaria y plugin. [onTap] recibe el payload de la
  /// notificación tocada (también si abrió la app desde cerrada).
  Future<void> init({
    required String channelName,
    required String timerChannelName,
    required void Function(String? payload) onTap,
  });

  /// Cancela todos los recordatorios pendientes (no la del temporizador).
  Future<void> cancelAll();

  /// Cancela una notificación, pendiente o ya mostrada.
  Future<void> cancel(int id);

  /// Programa UNA notificación (no se repite) para [at], hora local.
  Future<void> schedule({
    required int id,
    required DateTime at,
    required String title,
    required String body,
    required String payload,
    NotificationKind kind = NotificationKind.reminder,
  });

  /// Pide permiso (el sistema solo muestra el diálogo la primera vez).
  /// true si las notificaciones quedan permitidas.
  Future<bool> requestPermission();

  /// Abre los ajustes de notificaciones de la app en el sistema.
  Future<void> openSettings();
}
