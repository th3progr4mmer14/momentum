import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../l10n/l10n_x.dart';
import '../../../../shared/widgets/icon_badge.dart';
import '../../../habits/presentation/habit_style.dart';
import '../backup_actions.dart';
import '../providers/backup_providers.dart';

/// Sección "Datos" de Ajustes: exportar e importar respaldo.
class BackupSettingsSection extends ConsumerWidget {
  const BackupSettingsSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final theme = Theme.of(context);
    final days = ref.watch(daysSinceBackupProvider);
    final when = days == null ? l.backupNever : l.backupWhen(days);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 24, 4, 10),
          child: Text(l.settingsData, style: theme.textTheme.titleMedium),
        ),
        Card(
          child: Column(
            children: [
              // Builder: el origen de la hoja de Compartir es esta fila.
              Builder(
                builder: (tileContext) => ListTile(
                  leading: IconBadge(
                    icon: Icons.ios_share_rounded,
                    color: habitColors[8],
                  ),
                  title: Text(l.backupExport),
                  subtitle: Text(l.backupLastBackup(when)),
                  onTap: () => exportBackup(tileContext, ref),
                ),
              ),
              const Divider(height: 1, indent: 72),
              ListTile(
                leading: IconBadge(
                  icon: Icons.settings_backup_restore_rounded,
                  color: habitColors[9],
                ),
                title: Text(l.backupImport),
                subtitle: Text(l.backupImportHint),
                onTap: () => importBackup(context, ref),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
