import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/config/app_modules.dart';
import 'core/launch/launch_overlay.dart';
import 'core/launch/launch_providers.dart';
import 'core/router/app_router.dart';
import 'core/router/app_routes.dart';
import 'core/theme/app_theme.dart';
import 'features/home_widget/presentation/home_widget_sync.dart';
import 'features/map/presentation/providers/geofence_monitor.dart';
import 'features/habits/presentation/providers/habits_controller.dart';
import 'features/map/presentation/providers/trails_controller.dart';
import 'features/reminders/presentation/providers/reminder_providers.dart';
import 'features/settings/presentation/providers/settings_controller.dart';
import 'features/timer/presentation/providers/timer_providers.dart';
import 'features/timer/presentation/widgets/timer_host.dart';
import 'l10n/l10n_x.dart';

class App extends ConsumerStatefulWidget {
  const App({super.key});

  @override
  ConsumerState<App> createState() => _AppState();
}

class _AppState extends ConsumerState<App> {
  AppLifecycleListener? _lifecycle;
  StreamSubscription<void>? _widgetTaps;

  @override
  void initState() {
    super.initState();
    if (!AppModules.habits) return;

    // Recordatorios: se configura el plugin una vez; tocar una notificación
    // abre la lista de hábitos.
    final service = ref.read(reminderServiceProvider);
    final l = reminderLocalizations(
      ref.read(settingsControllerProvider).languageCode,
    );
    service.init(
      channelName: l.remindersChannel,
      timerChannelName: l.timerTitle,
      onTap: _openNotification,
    );

    _widgetTaps = ref
        .read(homeWidgetStoreProvider)
        .taps
        .listen((_) => _openFromWidget());

    // Al volver a primer plano: puede ser otro día (el timer de
    // todayProvider no corre con la app suspendida) y las horas ya pasadas
    // salen de la ventana de 48 h, así que se recalcula y reprograma.
    _lifecycle = AppLifecycleListener(
      onResume: () {
        ref.invalidate(todayProvider);
        ref.read(reminderServiceProvider).request();
      },
    );
  }

  /// Widget de la pantalla de inicio: muestra hoy, así que abre la lista en
  /// hoy aunque se estuviera viendo otro día u otra pantalla.
  void _openFromWidget() {
    ref.read(launchControllerProvider.notifier).enterDirectly();
    ref.invalidate(selectedDayProvider);
    ref.read(routerProvider).go(AppRoutes.habits);
  }

  /// Recordatorio: la lista de hábitos. Temporizador: su pantalla, que
  /// registra el tiempo y muestra el resumen.
  void _openNotification(String? payload) {
    ref.read(launchControllerProvider.notifier).enterDirectly();
    final router = ref.read(routerProvider);
    final habitId = timerHabitId(payload);
    if (habitId == null) return router.go(AppRoutes.habits);
    final route = AppRoutes.habitTimer(habitId);
    ref.read(timerScreenPresenceProvider).habitId = habitId;
    if (router.state.matchedLocation != route) router.go(route);
  }

  @override
  void dispose() {
    _lifecycle?.dispose();
    _widgetTaps?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final router = ref.watch(routerProvider);
    final settings = ref.watch(settingsControllerProvider);

    // Servicios de fondo de los módulos (ver core/config/app_modules.dart).
    // Con listen se mantienen vivos sin reconstruir la app en cada lectura.
    if (AppModules.map) {
      ref.listen(trailsControllerProvider, (_, _) {});
    }
    if (AppModules.map && AppModules.alerts) {
      ref.listen(geofenceMonitorProvider, (_, _) {});
    }
    // Reprograma los recordatorios con cada cambio (y al abrir la app).
    if (AppModules.habits) {
      ref.listen(reminderSyncProvider, (_, _) {});
      ref.listen(homeWidgetSyncProvider, (_, _) {});
    }

    return MaterialApp.router(
      // Iconos de la barra de estado legibles aunque no haya AppBar.
      builder: (context, child) => AnnotatedRegion<SystemUiOverlayStyle>(
        value: Theme.of(context).brightness == Brightness.dark
            ? SystemUiOverlayStyle.light
            : SystemUiOverlayStyle.dark,
        child: LaunchOverlay(
          child: AppModules.habits ? TimerHost(child: child!) : child!,
        ),
      ),
      onGenerateTitle: (context) => context.l10n.appName,
      debugShowCheckedModeBanner: false,
      routerConfig: router,
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      themeMode: settings.themeMode,
      locale: settings.locale, // null = idioma del sistema
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
    );
  }
}
