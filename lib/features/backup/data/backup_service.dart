import 'dart:io';

import 'package:drift/drift.dart';

import '../../../core/database/app_database.dart';
import '../../../shared/utils/day_key.dart';
import '../domain/backup_format.dart';

/// Respaldos de seguridad automáticos que se conservan (antes de importar).
const int maxSafetyBackups = 3;

/// Arma, escribe, valida e importa respaldos. No sabe nada de UI: la hoja
/// de Compartir y el selector de archivos viven en presentation.
class BackupService {
  final AppDatabase _db;

  /// Dónde va el archivo que se comparte (temporal).
  final Future<Directory> Function() _tempDir;

  /// Dónde van los respaldos de seguridad (documentos de la app).
  final Future<Directory> Function() _documentsDir;

  final DateTime Function() _now;

  BackupService(
    this._db, {
    required this._tempDir,
    required this._documentsDir,
    DateTime Function()? now,
  }) : _now = now ?? DateTime.now;

  /// Foto completa de la BD: todos los hábitos (también archivados), logs,
  /// retos y medallas.
  Future<BackupData> snapshot() async {
    final habits = await (_db.select(
      _db.habits,
    )..orderBy([(h) => OrderingTerm.asc(h.id)])).get();
    final logs = await (_db.select(
      _db.habitLogs,
    )..orderBy([(l) => OrderingTerm.asc(l.id)])).get();
    final challenges = await (_db.select(
      _db.challenges,
    )..orderBy([(c) => OrderingTerm.asc(c.id)])).get();
    final achievements = await (_db.select(
      _db.achievements,
    )..orderBy([(a) => OrderingTerm.asc(a.key)])).get();
    return BackupData(
      exportedAt: _now(),
      habits: habits,
      logs: logs,
      challenges: challenges,
      achievements: achievements,
    );
  }

  Future<String> exportJson() async => encodeBackup(await snapshot());

  /// Nombre del archivo exportado: momentum-backup-YYYY-MM-DD.json
  String exportFileName([DateTime? at]) =>
      'momentum-backup-${dayKey(at ?? _now())}.json';

  /// Escribe el respaldo en el directorio temporal y regresa el archivo
  /// (listo para la hoja de Compartir).
  Future<File> writeExportFile() async {
    final dir = await _tempDir();
    final file = File('${dir.path}/${exportFileName()}');
    await file.writeAsString(await exportJson(), flush: true);
    return file;
  }

  /// Valida un archivo sin tocar la BD. Lanza [BackupFormatException].
  BackupData parse(String source) => decodeBackup(source);

  /// Carpeta de los respaldos de seguridad automáticos.
  Future<Directory> safetyBackupDir() async {
    final docs = await _documentsDir();
    return Directory('${docs.path}/backups').create(recursive: true);
  }

  /// Guarda los datos ACTUALES en documentos/backups y deja solo los
  /// últimos [maxSafetyBackups]. El nombre lleva fecha y hora ordenables.
  Future<File> writeSafetyBackup() async {
    final dir = await safetyBackupDir();
    final now = _now();
    String two(int n) => n.toString().padLeft(2, '0');
    final stamp =
        '${dayKey(now)}_${two(now.hour)}${two(now.minute)}${two(now.second)}'
        '_${now.millisecond.toString().padLeft(3, '0')}';
    final file = File('${dir.path}/momentum-safety-$stamp.json');
    await file.writeAsString(await exportJson(), flush: true);

    final all =
        dir
            .listSync()
            .whereType<File>()
            .where(
              (f) => f.uri.pathSegments.last.startsWith('momentum-safety-'),
            )
            .toList()
          ..sort((a, b) => a.path.compareTo(b.path));
    final extra = all.length - maxSafetyBackups;
    if (extra > 0) {
      for (final old in all.take(extra)) {
        await old.delete();
      }
    }
    return file;
  }

  /// Borra TODO y escribe [data] con sus ids originales, en UNA transacción:
  /// si algo falla a la mitad, rollback y la BD queda como estaba.
  Future<void> replaceAll(BackupData data) {
    return _db.transaction(() async {
      await _db.delete(_db.achievements).go();
      await _db.delete(_db.challenges).go();
      await _db.delete(_db.habitLogs).go();
      await _db.delete(_db.habits).go();
      for (final h in data.habits) {
        await _db.into(_db.habits).insert(h);
      }
      for (final l in data.logs) {
        await _db.into(_db.habitLogs).insert(l);
      }
      for (final c in data.challenges) {
        await _db.into(_db.challenges).insert(c);
      }
      for (final a in data.achievements) {
        await _db.into(_db.achievements).insert(a);
      }
    });
  }

  /// Importación completa: primero un respaldo de seguridad de lo actual
  /// (si falla, no se toca nada) y luego el reemplazo transaccional.
  Future<File> importReplacing(BackupData data) async {
    final safety = await writeSafetyBackup();
    await replaceAll(data);
    return safety;
  }
}
