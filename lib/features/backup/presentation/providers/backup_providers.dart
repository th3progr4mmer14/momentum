import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../../core/database/database_providers.dart';
import '../../../../core/providers/providers.dart';
import '../../../habits/presentation/providers/habits_controller.dart';
import '../../data/backup_service.dart';
import '../../domain/backup_reminder.dart';

final backupServiceProvider = Provider<BackupService>(
  (ref) => BackupService(
    ref.watch(appDatabaseProvider),
    tempDir: getTemporaryDirectory,
    documentsDir: getApplicationDocumentsDirectory,
  ),
);

/// Lo que se guarda en SharedPreferences sobre los respaldos.
class BackupStatus {
  /// Último respaldo compartido con éxito (null = nunca).
  final DateTime? lastBackupAt;

  /// Día en que se ocultó el banner (se oculta solo ese día).
  final DateTime? reminderDismissedOn;

  const BackupStatus({this.lastBackupAt, this.reminderDismissedOn});
}

class BackupStatusController extends Notifier<BackupStatus> {
  static const _kLastBackup = 'backup_last_at';
  static const _kDismissed = 'backup_reminder_dismissed_on';

  SharedPreferences get _prefs => ref.read(sharedPreferencesProvider);

  DateTime? _read(String key) {
    final raw = _prefs.getString(key);
    return raw == null ? null : DateTime.tryParse(raw)?.toLocal();
  }

  @override
  BackupStatus build() => BackupStatus(
    lastBackupAt: _read(_kLastBackup),
    reminderDismissedOn: _read(_kDismissed),
  );

  Future<void> markBackedUp(DateTime at) async {
    state = BackupStatus(
      lastBackupAt: at,
      reminderDismissedOn: state.reminderDismissedOn,
    );
    await _prefs.setString(_kLastBackup, at.toUtc().toIso8601String());
  }

  Future<void> dismissReminderFor(DateTime today) async {
    state = BackupStatus(
      lastBackupAt: state.lastBackupAt,
      reminderDismissedOn: today,
    );
    await _prefs.setString(_kDismissed, today.toUtc().toIso8601String());
  }
}

final backupStatusProvider =
    NotifierProvider<BackupStatusController, BackupStatus>(
      BackupStatusController.new,
    );

/// Días desde el último respaldo (0 = hoy), o null si nunca.
final daysSinceBackupProvider = Provider<int?>(
  (ref) => daysSinceBackup(
    ref.watch(backupStatusProvider).lastBackupAt,
    ref.watch(todayProvider),
  ),
);

/// ¿Mostrar el banner de respaldo en la lista de hábitos?
final showBackupReminderProvider = Provider<bool>((ref) {
  final status = ref.watch(backupStatusProvider);
  return shouldShowBackupReminder(
    lastBackup: status.lastBackupAt,
    today: ref.watch(todayProvider),
    dismissedOn: status.reminderDismissedOn,
  );
});
