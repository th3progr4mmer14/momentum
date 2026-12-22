import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../l10n/l10n_x.dart';
import 'providers/reminder_providers.dart';

/// Pide permiso de notificaciones (el sistema solo pregunta la primera vez).
/// Si quedan negadas, avisa con un botón para abrir los Ajustes del sistema.
Future<void> ensureReminderPermission(
  BuildContext context,
  WidgetRef ref,
) async {
  final service = ref.read(reminderServiceProvider);
  bool granted;
  try {
    granted = await service.requestPermission();
  } catch (_) {
    granted = true; // sin plugin (p. ej. escritorio): no estorbar
  }
  if (granted || !context.mounted) return;

  final l = context.l10n;
  await showDialog<void>(
    context: context,
    builder: (ctx) => AlertDialog(
      icon: const Icon(Icons.notifications_off_outlined),
      title: Text(l.reminderPermissionTitle),
      content: Text(l.reminderPermissionMessage),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(ctx).pop(),
          child: Text(l.cancel),
        ),
        FilledButton(
          onPressed: () {
            Navigator.of(ctx).pop();
            service.openSettings();
          },
          child: Text(l.reminderOpenSettings),
        ),
      ],
    ),
  );
}
