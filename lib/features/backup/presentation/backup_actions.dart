import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart' show DateFormat;
import 'package:share_plus/share_plus.dart';

import '../../../l10n/l10n_x.dart';
import '../../../shared/widgets/confirm_dialog.dart';
import '../domain/backup_format.dart';
import 'providers/backup_providers.dart';

/// Rectángulo del widget de [context] en pantalla. En iPad la hoja de
/// Compartir es un popover y truena si no sabe de dónde salir.
Rect? shareOriginOf(BuildContext context) {
  final box = context.findRenderObject();
  if (box is! RenderBox || !box.hasSize) return null;
  return box.localToGlobal(Offset.zero) & box.size;
}

void _snack(BuildContext context, String text) {
  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
}

/// Escribe el respaldo y abre la hoja de Compartir. Solo si el usuario
/// completa una acción (p. ej. "Guardar en Archivos") se registra la fecha.
Future<void> exportBackup(BuildContext context, WidgetRef ref) async {
  final l = context.l10n;
  final origin = shareOriginOf(context);
  final service = ref.read(backupServiceProvider);
  try {
    final file = await service.writeExportFile();
    final result = await SharePlus.instance.share(
      ShareParams(
        files: [XFile(file.path, mimeType: 'application/json')],
        subject: service.exportFileName(),
        sharePositionOrigin: origin,
      ),
    );
    if (result.status != ShareResultStatus.success) return;
    await ref.read(backupStatusProvider.notifier).markBackedUp(DateTime.now());
    if (context.mounted) _snack(context, l.backupSaved);
  } catch (_) {
    if (context.mounted) _snack(context, l.backupExportFailed);
  }
}

String backupErrorMessage(AppLocalizations l, BackupFormatException e) {
  final detail = e.detail ?? '?';
  return switch (e.code) {
    BackupErrorCode.invalidJson => l.backupErrorInvalidJson,
    BackupErrorCode.wrongApp => l.backupErrorWrongApp,
    BackupErrorCode.unsupportedVersion => l.backupErrorUnsupportedVersion(
      detail,
    ),
    BackupErrorCode.invalidField => l.backupErrorInvalidField(detail),
    BackupErrorCode.orphanLog => l.backupErrorOrphanLog(detail),
    BackupErrorCode.duplicate => l.backupErrorDuplicate(detail),
  };
}

Future<void> _showInvalid(BuildContext context, String message) {
  final l = context.l10n;
  return showDialog<void>(
    context: context,
    builder: (ctx) => AlertDialog(
      icon: const Icon(Icons.error_outline),
      title: Text(l.backupInvalidTitle),
      content: Text(message),
      actions: [
        FilledButton(
          onPressed: () => Navigator.of(ctx).pop(),
          child: Text(MaterialLocalizations.of(ctx).okButtonLabel),
        ),
      ],
    ),
  );
}

/// Elegir archivo -> validar (sin tocar la BD) -> confirmar -> respaldo de
/// seguridad -> reemplazar todo en una transacción.
Future<void> importBackup(BuildContext context, WidgetRef ref) async {
  final l = context.l10n;
  final service = ref.read(backupServiceProvider);

  final picked = await FilePicker.pickFile(
    type: FileType.custom,
    allowedExtensions: const ['json'],
  );
  if (picked == null || !context.mounted) return;

  final BackupData data;
  try {
    final text = utf8.decode(await picked.readAsBytes());
    data = service.parse(text);
  } on BackupFormatException catch (e) {
    if (context.mounted) await _showInvalid(context, backupErrorMessage(l, e));
    return;
  } on FormatException {
    // No es texto UTF-8 (p. ej. un binario renombrado a .json).
    if (context.mounted) await _showInvalid(context, l.backupErrorInvalidJson);
    return;
  }
  if (!context.mounted) return;

  final locale = Localizations.localeOf(context).toString();
  final date = DateFormat.yMMMd(locale).add_Hm().format(data.exportedAt);
  final ok = await showConfirmDialog(
    context,
    title: l.backupImportConfirmTitle,
    message: l.backupImportConfirmMessage(
      date,
      l.backupHabitCount(data.habits.length),
      l.backupLogCount(data.logs.length),
    ),
    confirmLabel: l.backupImportReplace,
  );
  if (!ok) return;

  try {
    await service.importReplacing(data);
    if (context.mounted) _snack(context, l.backupImported);
  } catch (_) {
    if (context.mounted) _snack(context, l.backupImportFailed);
  }
}
