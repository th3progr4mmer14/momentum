import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:home_widget/home_widget.dart';

import '../../features/authentication/presentation/providers/auth_controller.dart';
import '../../features/habits/presentation/providers/habit_stats_providers.dart';
import '../../features/habits/presentation/providers/habits_controller.dart';
import '../config/app_modules.dart';

/// ¿La app se abrió (desde cerrada) tocando un widget o una notificación?
/// Se pregunta antes del primer frame, con la splash nativa todavía puesta.
Future<bool> launchedFromTap() async {
  if (kIsWeb) return false;
  final ios = defaultTargetPlatform == TargetPlatform.iOS;
  if (!ios && defaultTargetPlatform != TargetPlatform.android) return false;
  try {
    final (widget, notification) = await (
      ios ? HomeWidget.initiallyLaunchedFromHomeWidget() : Future.value(),
      FlutterLocalNotificationsPlugin().getNotificationAppLaunchDetails(),
    ).wait.timeout(const Duration(milliseconds: 300));
    return widget != null || (notification?.didNotificationLaunchApp ?? false);
  } catch (e) {
    debugPrint('No se pudo saber cómo se abrió la app: $e');
    return false;
  }
}

/// true = entrar directo, sin la animación de arranque.
class LaunchController extends Notifier<bool> {
  final bool _direct;

  LaunchController([this._direct = false]);

  @override
  bool build() => _direct;

  /// iOS puede avisar del toque en la notificación cuando la animación ya
  /// empezó: se corta ahí.
  void enterDirectly() => state = true;
}

final launchControllerProvider = NotifierProvider<LaunchController, bool>(
  LaunchController.new,
);

/// ¿Ya hay algo que mostrar debajo de la splash? Un error también cuenta: la
/// pantalla sabe mostrarlo.
final launchReadyProvider = Provider<bool>((ref) {
  bool settled(AsyncValue<Object?> v) => v.hasValue || v.hasError;

  // Se leen todos desde el principio para que carguen durante la animación.
  final data =
      !AppModules.habits ||
      [
        ref.watch(activeHabitsProvider),
        ref.watch(habitLogsIndexProvider),
      ].every(settled);
  return switch (ref.watch(authControllerProvider.select((s) => s.status))) {
    AuthStatus.unknown => false,
    AuthStatus.unauthenticated => true,
    AuthStatus.authenticated => data,
  };
});
