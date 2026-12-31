import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/config/app_modules.dart';
import '../../../../core/router/app_routes.dart';
import '../../../../l10n/l10n_x.dart';
import '../../../../shared/widgets/content_width.dart';
import '../../../../shared/widgets/icon_badge.dart';
import '../../../../shared/widgets/page_header.dart';
import '../../../backup/presentation/widgets/backup_settings_section.dart';
import '../../../habits/presentation/habit_style.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;

    final items = <(IconData, Color, String, String)>[
      (
        Icons.palette_rounded,
        habitColors[2],
        l.settingsAppearance,
        AppRoutes.settingsAppearance,
      ),
      (
        Icons.notifications_rounded,
        habitColors[4],
        l.settingsNotifications,
        AppRoutes.settingsNotifications,
      ),
      // Solo tiene sentido con dispositivos o alertas.
      if (AppModules.devices || AppModules.alerts)
        (
          Icons.speed_rounded,
          habitColors[6],
          l.settingsMonitoring,
          AppRoutes.settingsMonitoring,
        ),
      (
        Icons.info_rounded,
        habitColors[0],
        l.settingsAbout,
        AppRoutes.settingsAbout,
      ),
    ];

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: ContentWidth(
          child: Column(
            children: [
              PageHeader(title: l.navSettings),
              Expanded(
                child: ListView(
                  padding: EdgeInsets.fromLTRB(
                    16,
                    4,
                    16,
                    MediaQuery.paddingOf(context).bottom + 24,
                  ),
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(4, 0, 4, 10),
                      child: Text(
                        l.settingsPreferences,
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                    ),
                    Card(
                      child: Column(
                        children: [
                          for (final (i, item) in items.indexed) ...[
                            if (i > 0) const Divider(height: 1, indent: 72),
                            ListTile(
                              leading: IconBadge(icon: item.$1, color: item.$2),
                              title: Text(item.$3),
                              trailing: const Icon(Icons.chevron_right_rounded),
                              onTap: () => context.push(item.$4),
                            ),
                          ],
                        ],
                      ),
                    ),
                    // Respaldo de los hábitos (exportar / importar).
                    if (AppModules.habits) const BackupSettingsSection(),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
