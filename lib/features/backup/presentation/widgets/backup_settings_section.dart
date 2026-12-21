import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../l10n/l10n_x.dart';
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
          padding: const EdgeInsets.fromLTRB(4, 16, 4, 8),
          child: Text(
            l.settingsData,
            style: theme.textTheme.titleSmall?.copyWith(
              color: theme.colorScheme.primary,
            ),
          ),
        ),
        Card(
          child: Column(
            children: [
              // Builder: el origen de la hoja de Compartir es esta fila.
              Builder(
                builder: (tileContext) => ListTile(
                  leading: const Icon(Icons.ios_share),
                  title: Text(l.backupExport),
                  subtitle: Text(l.backupLastBackup(when)),
                  onTap: () => exportBackup(tileContext, ref),
                ),
              ),
              const Divider(height: 1, indent: 16, endIndent: 16),
              ListTile(
                leading: const Icon(Icons.restore_page_outlined),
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
