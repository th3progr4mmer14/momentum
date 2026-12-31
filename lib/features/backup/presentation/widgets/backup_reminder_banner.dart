import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../l10n/l10n_x.dart';
import '../../../habits/presentation/providers/habits_controller.dart';
import '../backup_actions.dart';
import '../providers/backup_providers.dart';

/// Aviso de una línea: "N días sin respaldar", botón y X (ocultar por hoy).
/// La lista decide cuándo mostrarlo (showBackupReminderProvider).
class BackupReminderBanner extends ConsumerWidget {
  const BackupReminderBanner({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final scheme = Theme.of(context).colorScheme;
    final days = ref.watch(daysSinceBackupProvider);

    return Card(
      margin: const EdgeInsets.only(top: 4, bottom: 4),
      child: Padding(
        padding: const EdgeInsets.only(left: 14),
        child: Row(
          children: [
            Icon(Icons.save_alt_rounded, size: 20, color: scheme.tertiary),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                days == null
                    ? l.backupReminderNever
                    : l.backupReminderDays(days),
                style: Theme.of(context).textTheme.labelLarge,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            // Builder: el origen de la hoja de Compartir es este botón.
            Builder(
              builder: (btnContext) => TextButton(
                style: TextButton.styleFrom(
                  foregroundColor: scheme.brightness == Brightness.dark
                      ? scheme.primary
                      : null,
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                ),
                onPressed: () => exportBackup(btnContext, ref),
                child: Text(l.backupReminderAction),
              ),
            ),
            IconButton(
              tooltip: l.backupReminderDismiss,
              iconSize: 20,
              color: scheme.onSurfaceVariant,
              onPressed: () => ref
                  .read(backupStatusProvider.notifier)
                  .dismissReminderFor(ref.read(todayProvider)),
              icon: const Icon(Icons.close_rounded),
            ),
          ],
        ),
      ),
    );
  }
}
