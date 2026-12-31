import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:latlong2/latlong.dart';

import '../../features/alerts/presentation/screens/alerts_screen.dart';
import '../../features/authentication/presentation/providers/auth_controller.dart';
import '../../features/authentication/presentation/screens/login_screen.dart';
import '../../features/authentication/presentation/screens/splash_screen.dart';
import '../../features/challenges/presentation/providers/challenge_providers.dart';
import '../../features/challenges/presentation/screens/challenges_screen.dart';
import '../../features/challenges/presentation/widgets/celebration_host.dart';
import '../../features/dashboard/presentation/screens/dashboard_screen.dart';
import '../../features/devices/presentation/screens/device_form_screen.dart';
import '../../features/devices/presentation/screens/devices_screen.dart';
import '../../features/habits/presentation/screens/habit_form_screen.dart';
import '../../features/stats/presentation/screens/stats_screen.dart';
import '../../features/habits/presentation/screens/habits_screen.dart';
import '../../features/map/presentation/screens/geofence_form_screen.dart';
import '../../features/map/presentation/screens/geofences_screen.dart';
import '../../features/map/presentation/screens/map_screen.dart';
import '../../features/reports/presentation/screens/reports_screen.dart';
import '../../features/settings/presentation/screens/about_screen.dart';
import '../../features/settings/presentation/screens/appearance_screen.dart';
import '../../features/settings/presentation/screens/monitoring_screen.dart';
import '../../features/settings/presentation/screens/notifications_screen.dart';
import '../../features/settings/presentation/screens/settings_screen.dart';
import '../../features/inventario/presentation/screens/inventario_form_screen.dart';
import '../../features/inventario/presentation/screens/inventario_screen.dart';
import '../../features/timer/presentation/screens/habit_timer_screen.dart';
import '../../features/work_order/presentation/screens/work_order_form_screen.dart';
import '../../features/work_order/presentation/screens/work_order_screen.dart';
import '../../features/api_demo/presentation/screens/api_demo_screen.dart';
import '../../shared/widgets/app_shell.dart';
import '../config/app_modules.dart';
import 'app_routes.dart';

/// Puente entre Riverpod y go_router: avisa al router cuando cambia la sesión.
class _RouterRefresh extends ChangeNotifier {
  void refresh() => notifyListeners();
}

/// Primera pantalla después de iniciar sesión: la primera de los módulos
/// activos (Ajustes siempre existe).
String _homeRoute() {
  final candidates = <(bool, String)>[
    (AppModules.habits, AppRoutes.habits),
    (AppModules.dashboard, AppRoutes.dashboard),
    (AppModules.devices, AppRoutes.devices),
    (AppModules.alerts, AppRoutes.alerts),
    (AppModules.map, AppRoutes.map),
    (AppModules.reports, AppRoutes.reports),
  ];
  return candidates
      .firstWhere((c) => c.$1, orElse: () => (true, AppRoutes.settings))
      .$2;
}

/// Pestañas principales, en el orden de la barra.
final List<AppTab> _tabs = [
  if (AppModules.habits) ...[
    AppTab(
      route: AppRoutes.habits,
      icon: Icons.check_circle_outline_rounded,
      selectedIcon: Icons.check_circle_rounded,
      label: (l) => l.navHabits,
    ),
    AppTab(
      route: AppRoutes.stats,
      icon: Icons.bar_chart_rounded,
      selectedIcon: Icons.bar_chart_rounded,
      label: (l) => l.navStats,
    ),
    AppTab(
      route: AppRoutes.challenges,
      icon: Icons.emoji_events_outlined,
      selectedIcon: Icons.emoji_events_rounded,
      label: (l) => l.navChallenges,
    ),
  ],
  AppTab(
    route: AppRoutes.settings,
    icon: Icons.settings_outlined,
    selectedIcon: Icons.settings_rounded,
    label: (l) => l.navSettings,
  ),
];

final routerProvider = Provider<GoRouter>((ref) {
  final refresh = _RouterRefresh();
  final rootKey = GlobalKey<NavigatorState>();

  ref.listen<AuthStatus>(
    authControllerProvider.select((s) => s.status),
    (_, _) => refresh.refresh(),
  );
  ref.onDispose(refresh.dispose);

  // Ruta pedida (al tocar una notificación) antes de saber si hay sesión.
  String? pending;

  return GoRouter(
    navigatorKey: rootKey,
    initialLocation: AppRoutes.splash,
    refreshListenable: refresh,
    redirect: (context, state) {
      final status = ref.read(authControllerProvider).status;
      final loc = state.matchedLocation;

      switch (status) {
        case AuthStatus.unknown:
          if (loc == AppRoutes.splash) return null;
          if (loc != AppRoutes.login) pending = state.uri.toString();
          return AppRoutes.splash;
        case AuthStatus.unauthenticated:
          return loc == AppRoutes.login ? null : AppRoutes.login;
        case AuthStatus.authenticated:
          if (loc != AppRoutes.login && loc != AppRoutes.splash) return null;
          final target = pending ?? _homeRoute();
          pending = null;
          return target;
      }
    },
    routes: [
      // ---- Núcleo ----
      GoRoute(path: AppRoutes.splash, builder: (_, _) => const SplashScreen()),
      GoRoute(path: AppRoutes.login, builder: (_, _) => const LoginScreen()),

      // ---- Módulos (se activan en core/config/app_modules.dart) ----
      if (AppModules.dashboard)
        GoRoute(
          path: AppRoutes.dashboard,
          builder: (_, _) => const DashboardScreen(),
        ),
      if (AppModules.devices)
        GoRoute(
          path: AppRoutes.devices,
          builder: (_, _) => const DevicesScreen(),
          routes: [
            // 'new' va antes que ':id' para que no lo confunda con un id.
            GoRoute(path: 'new', builder: (_, _) => const DeviceFormScreen()),
            GoRoute(
              path: ':id',
              builder: (_, state) =>
                  DeviceFormScreen(deviceId: state.pathParameters['id']),
            ),
          ],
        ),
      if (AppModules.map)
        GoRoute(
          path: AppRoutes.map,
          builder: (_, _) => const MapScreen(),
          routes: [
            GoRoute(
              path: 'geofences',
              builder: (_, _) => const GeofencesScreen(),
              routes: [
                // 'extra' trae el punto del mapa cuando se crea con
                // pulsación larga.
                GoRoute(
                  path: 'new',
                  builder: (_, state) => GeofenceFormScreen(
                    initialPoint: state.extra is LatLng
                        ? state.extra as LatLng
                        : null,
                  ),
                ),
                GoRoute(
                  path: ':id',
                  builder: (_, state) => GeofenceFormScreen(
                    geofenceId: state.pathParameters['id'],
                  ),
                ),
              ],
            ),
          ],
        ),
      if (AppModules.reports)
        GoRoute(
          path: AppRoutes.reports,
          builder: (_, _) => const ReportsScreen(),
        ),
      if (AppModules.alerts)
        GoRoute(
          path: AppRoutes.alerts,
          builder: (_, _) => const AlertsScreen(),
        ),

      if (AppModules.inventario)
        GoRoute(
          path: AppRoutes.inventario,
          builder: (_, _) => const InventarioScreen(),
          routes: [
            // 'new' va antes que ':id' para que no lo confunda con un id.
            GoRoute(
              path: 'new',
              builder: (_, _) => const InventarioFormScreen(),
            ),
            GoRoute(
              path: ':id',
              builder: (_, state) =>
                  InventarioFormScreen(itemId: state.pathParameters['id']),
            ),
          ],
        ),
      if (AppModules.workOrder)
        GoRoute(
          path: AppRoutes.workOrder,
          builder: (_, _) => const WorkOrderScreen(),
          routes: [
            // 'new' va antes que ':id' para que no lo confunda con un id.
            GoRoute(
              path: 'new',
              builder: (_, _) => const WorkOrderFormScreen(),
            ),
            GoRoute(
              path: ':id',
              builder: (_, state) =>
                  WorkOrderFormScreen(itemId: state.pathParameters['id']),
            ),
          ],
        ),
      if (AppModules.apiDemo)
        GoRoute(
          path: AppRoutes.apiDemo,
          builder: (_, _) => const ApiDemoScreen(),
        ),
      // ---- Núcleo: ajustes ----
      // Las pestañas (barra flotante). Van en el mismo orden que _tabs. Las
      // pantallas internas usan el navegador raíz: tapan la barra.
      StatefulShellRoute.indexedStack(
        parentNavigatorKey: rootKey,
        builder: (_, _, shell) {
          if (!AppModules.habits) return AppShell(shell: shell, tabs: _tabs);
          return CelebrationHost(
            child: Consumer(
              builder: (_, ref, _) => AppShell(
                shell: shell,
                tabs: _tabs,
                badges: {
                  if (ref.watch(challengesBadgeProvider)) AppRoutes.challenges,
                },
              ),
            ),
          );
        },
        branches: [
          if (AppModules.habits) ...[
            StatefulShellBranch(
              routes: [
                GoRoute(
                  path: AppRoutes.habits,
                  builder: (_, _) => const HabitsScreen(),
                  routes: [
                    // 'new' va antes que ':id' para que no lo confunda con
                    // un id.
                    GoRoute(
                      path: 'new',
                      parentNavigatorKey: rootKey,
                      builder: (_, _) => const HabitFormScreen(),
                    ),
                    // Hermana de ':id' y no hija: volver regresa a la lista.
                    GoRoute(
                      path: ':id/timer',
                      parentNavigatorKey: rootKey,
                      builder: (_, state) => HabitTimerScreen(
                        habitId:
                            int.tryParse(state.pathParameters['id'] ?? '') ??
                            -1,
                      ),
                    ),
                    GoRoute(
                      path: ':id',
                      parentNavigatorKey: rootKey,
                      builder: (_, state) => HabitFormScreen(
                        habitId: int.tryParse(state.pathParameters['id'] ?? ''),
                      ),
                    ),
                  ],
                ),
              ],
            ),
            StatefulShellBranch(
              routes: [
                GoRoute(
                  path: AppRoutes.stats,
                  builder: (_, _) => const StatsScreen(),
                ),
              ],
            ),
            StatefulShellBranch(
              routes: [
                GoRoute(
                  path: AppRoutes.challenges,
                  builder: (_, _) => const ChallengesScreen(),
                ),
              ],
            ),
          ],
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AppRoutes.settings,
                builder: (_, _) => const SettingsScreen(),
                routes: [
                  GoRoute(
                    path: 'appearance',
                    parentNavigatorKey: rootKey,
                    builder: (_, _) => const AppearanceScreen(),
                  ),
                  GoRoute(
                    path: 'notifications',
                    parentNavigatorKey: rootKey,
                    builder: (_, _) => const NotificationsScreen(),
                  ),
                  GoRoute(
                    path: 'monitoring',
                    parentNavigatorKey: rootKey,
                    builder: (_, _) => const MonitoringScreen(),
                  ),
                  GoRoute(
                    path: 'about',
                    parentNavigatorKey: rootKey,
                    builder: (_, _) => const AboutScreen(),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    ],
  );
});
