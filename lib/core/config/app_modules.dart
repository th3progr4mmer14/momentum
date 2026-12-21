/// PANEL DE MÓDULOS
/// -----------------------------------------------------------------------
/// Cambia los `enableX` a true/false según el proyecto. El router, el menú,
/// el dashboard, los reportes y los servicios de fondo leen los valores
/// "efectivos" de abajo, que ya respetan las dependencias entre módulos.
///
/// Importante: apagar un módulo lo oculta, pero su código y sus paquetes
/// siguen en el repo. Para quitarlos del todo mira el README ("Quitar un
/// módulo por completo").
///
/// Autenticación, ajustes e idiomas son parte del núcleo y no se apagan.
class AppModules {
  AppModules._();

  // ---- Núcleo ----
  /// false = la app entra directo sin pantalla de login (apps personales).
  static const bool requireLogin = false;

  // ---- Interruptores (edita aquí) ----
  static const bool enableHabits = true;
  static const bool enableDashboard = false;
  static const bool enableDevices = false;
  static const bool enableAlerts = false;
  static const bool enableMap = false; // necesita Dispositivos
  static const bool enableReports = false; // necesita Dispositivos y/o Alertas
  static const bool enableApiDemo =
      false; // ejemplo que consume una API publica
  static const bool enableWorkOrder = false;
  static const bool enableInventario = false;

  // ---- Valores efectivos (úsalos en el código, no los de arriba) ----
  static const bool habits = enableHabits;
  static const bool dashboard = enableDashboard;
  static const bool devices = enableDevices;
  static const bool alerts = enableAlerts;
  static const bool map = enableMap && enableDevices;
  static const bool reports = enableReports && (enableDevices || enableAlerts);
  static const bool apiDemo = enableApiDemo;
  static const bool workOrder = enableWorkOrder;
  static const bool inventario = enableInventario;
}
