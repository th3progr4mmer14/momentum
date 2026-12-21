import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../l10n/l10n_x.dart';
import '../../../habits/presentation/providers/habits_controller.dart';
import '../backup_actions.dart';
import '../providers/backup_providers.dart';

/// Aviso discreto: "Hace N días que no respaldas tus hábitos".
/// La lista decide cuándo mostrarlo (showBackupReminderProvider).
class BackupReminderBanner extends ConsumerWidget {
  const BackupReminderBanner({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final scheme = Theme.of(context).colorScheme;
    final days = ref.watch(daysSinceBackupProvider);

    return Card(
      elevation: 0,
      color: scheme.secondaryContainer.withValues(alpha: 0.6),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 8, 4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(
                  Icons.cloud_upload_outlined,
                  color: scheme.onSecondaryContainer,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    days == null
                        ? l.backupReminderNever
                        : l.backupReminderDays(days),
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: scheme.onSecondaryContainer,
                    ),
                  ),
                ),
              ],
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                TextButton(
                  onPressed: () => ref
                      .read(backupStatusProvider.notifier)
                      .dismissReminderFor(ref.read(todayProvider)),
                  child: Text(l.backupReminderDismiss),
                ),
                // Builder: el origen de la hoja de Compartir es este botón.
                Builder(
                  builder: (btnContext) => TextButton(
                    onPressed: () => exportBackup(btnContext, ref),
                    child: Text(l.backupReminderAction),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
