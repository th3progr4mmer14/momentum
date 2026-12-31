import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/config/app_modules.dart';
import '../../core/router/app_routes.dart';
import '../../core/theme/app_tokens.dart';
import '../../features/authentication/presentation/providers/auth_controller.dart';
import '../../l10n/l10n_x.dart';

/// Menú principal: se usa dentro del Drawer (móvil) o fijo a la izquierda (ancho).
/// Solo muestra los módulos activos en core/config/app_modules.dart.
class AppMenu extends ConsumerWidget {
  final String currentRoute;
  final bool closeOnTap;

  const AppMenu({
    super.key,
    required this.currentRoute,
    required this.closeOnTap,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final theme = Theme.of(context);
    final user = ref.watch(authControllerProvider).user;
    final name = user?.name ?? '';

    final items = <(String, IconData, String)>[
      if (AppModules.habits) ...[
        (AppRoutes.habits, Icons.check_circle_outline_rounded, l.navHabits),
        (AppRoutes.stats, Icons.bar_chart_rounded, l.navStats),
        (AppRoutes.challenges, Icons.emoji_events_outlined, l.navChallenges),
      ],
      if (AppModules.dashboard)
        (AppRoutes.dashboard, Icons.dashboard_outlined, l.navDashboard),
      if (AppModules.devices)
        (AppRoutes.devices, Icons.devices_other_outlined, l.navDevices),
      if (AppModules.map) (AppRoutes.map, Icons.map_outlined, l.navMap),
      if (AppModules.alerts)
        (AppRoutes.alerts, Icons.notifications_active_outlined, l.navAlerts),
      if (AppModules.reports)
        (AppRoutes.reports, Icons.description_outlined, l.navReports),
      if (AppModules.inventario)
        (AppRoutes.inventario, Icons.folder_outlined, l.navInventario),
      if (AppModules.workOrder)
        (AppRoutes.workOrder, Icons.build_outlined, l.navWorkOrder),
      if (AppModules.apiDemo)
        (AppRoutes.apiDemo, Icons.cloud_outlined, l.navApiDemo),
      (AppRoutes.settings, Icons.settings_outlined, l.navSettings),
    ];

    return SafeArea(
      child: Column(
        children: [
          // Sin login no hay usuario que mostrar: va el nombre de la app.
          if (!AppModules.requireLogin)
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 28, 16, 20),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text(l.appName, style: theme.textTheme.headlineSmall),
              ),
            )
          else
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 24, 16, 16),
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 24,
                    backgroundColor: theme.colorScheme.primaryContainer,
                    child: Text(
                      name.isNotEmpty ? name[0].toUpperCase() : '?',
                      style: TextStyle(
                        color: theme.colorScheme.onPrimaryContainer,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          name,
                          style: theme.textTheme.titleMedium,
                          overflow: TextOverflow.ellipsis,
                        ),
                        Text(
                          user?.email ?? '',
                          style: theme.textTheme.bodySmall,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          if (AppModules.requireLogin) const Divider(height: 1),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(8),
              children: [
                for (final item in items)
                  ListTile(
                    selected: currentRoute == item.$1,
                    selectedTileColor: theme.colorScheme.primary,
                    selectedColor: theme.colorScheme.onPrimary,
                    shape: const RoundedRectangleBorder(
                      borderRadius: AppRadii.controlAll,
                    ),
                    leading: Icon(item.$2),
                    title: Text(item.$3),
                    onTap: () {
                      if (closeOnTap) Navigator.of(context).pop();
                      if (currentRoute != item.$1) context.go(item.$1);
                    },
                  ),
              ],
            ),
          ),
          if (AppModules.requireLogin) ...[
            const Divider(height: 1),
            ListTile(
              leading: const Icon(Icons.logout),
              title: Text(l.logout),
              onTap: () => ref.read(authControllerProvider.notifier).logout(),
            ),
          ],
        ],
      ),
    );
  }
}
