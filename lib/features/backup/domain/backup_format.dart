import 'dart:convert';

import 'package:flutter/widgets.dart' show StringCharacters;

import '../../../core/database/app_database.dart';
import '../../../shared/utils/day_key.dart';
import '../../challenges/data/tables.dart';
import '../../habits/data/tables.dart';
import '../../habits/domain/reminder_times.dart';

/// Identificador que va en todo respaldo ("app": "momentum").
const String backupAppId = 'momentum';

/// Versión del FORMATO del archivo. Es independiente del schemaVersion de
/// Drift: solo sube cuando cambia la forma del JSON.
///
/// - 1: hábitos y logs.
/// - 2: + reminderEnabled y reminderTimes (lista "HH:mm") en cada hábito.
/// - 3: + reminderMessage (texto o null) en cada hábito.
/// - 4: + timeOfDay (nombre de HabitMoment) en cada hábito.
/// - 5: + archivedAt en cada hábito y completedAt en cada log (fecha o null).
/// - 6: + challenges y achievements.
const int backupFormatVersion = 6;

/// Por qué un archivo no se puede importar. La UI traduce cada código.
enum BackupErrorCode {
  /// No es JSON (o no es un objeto JSON).
  invalidJson,

  /// Es JSON pero no de Momentum.
  wrongApp,

  /// formatVersion desconocido (más nuevo que esta app, o inválido).
  unsupportedVersion,

  /// Falta un campo obligatorio o tiene el tipo/valor equivocado.
  invalidField,

  /// Un log apunta a un hábito que no viene en el archivo.
  orphanLog,

  /// Ids repetidos, o dos logs del mismo hábito en el mismo día.
  duplicate,
}

class BackupFormatException implements Exception {
  final BackupErrorCode code;

  /// Dónde está el problema, p. ej. "habits[2].type" o "logs[10].habitId=7".
  final String? detail;

  const BackupFormatException(this.code, [this.detail]);

  @override
  String toString() =>
      'BackupFormatException(${code.name}${detail == null ? '' : ': $detail'})';
}

/// Contenido de un respaldo: TODOS los hábitos (también archivados) y TODOS
/// los logs, con sus ids originales.
class BackupData {
  final DateTime exportedAt;
  final List<Habit> habits;
  final List<HabitLog> logs;
  final List<Challenge> challenges;
  final List<Achievement> achievements;

  const BackupData({
    required this.exportedAt,
    required this.habits,
    required this.logs,
    this.challenges = const [],
    this.achievements = const [],
  });
}

// ------------------------------------------------------------------ Exportar

/// Fechas en ISO8601 y en UTC (con "Z"), para que no dependan de la zona
/// horaria del teléfono que exporta.
String _iso(DateTime d) => d.toUtc().toIso8601String();

String? _isoOrNull(DateTime? d) => d == null ? null : _iso(d);

Map<String, Object?> _habitToJson(Habit h) => {
  'id': h.id,
  'name': h.name,
  'color': h.color,
  'icon': h.icon,
  'type': h.type.name,
  'target': h.target,
  'unit': h.unit,
  'period': h.period.name,
  'sortOrder': h.sortOrder,
  'archived': h.archived,
  'createdAt': _iso(h.createdAt),
  'reminderEnabled': h.reminderEnabled,
  'reminderTimes': [
    for (final t in decodeReminderTimes(h.reminderTimes)) t.format(),
  ],
  'reminderMessage': h.reminderMessage,
  'timeOfDay': h.timeOfDay.name,
  'archivedAt': _isoOrNull(h.archivedAt),
};

Map<String, Object?> _logToJson(HabitLog l) => {
  'id': l.id,
  'habitId': l.habitId,
  'day': l.day,
  'value': l.value,
  'completedAt': _isoOrNull(l.completedAt),
};

Map<String, Object?> _challengeToJson(Challenge c) => {
  'id': c.id,
  'habitId': c.habitId,
  'durationDays': c.durationDays,
  'period': c.period.name,
  'startDate': c.startDate,
  'status': c.status.name,
  'endedAt': _isoOrNull(c.endedAt),
  'reviewed': c.reviewed,
  'createdAt': _iso(c.createdAt),
};

Map<String, Object?> _achievementToJson(Achievement a) => {
  'key': a.key,
  'unlockedAt': _iso(a.unlockedAt),
  'seen': a.seen,
  'habitName': a.habitName,
};

Map<String, Object?> backupToJson(BackupData data) => {
  'app': backupAppId,
  'formatVersion': backupFormatVersion,
  'exportedAt': _iso(data.exportedAt),
  'habits': [for (final h in data.habits) _habitToJson(h)],
  'logs': [for (final l in data.logs) _logToJson(l)],
  'challenges': [for (final c in data.challenges) _challengeToJson(c)],
  'achievements': [for (final a in data.achievements) _achievementToJson(a)],
};

/// JSON con sangría: el archivo es pequeño y así se puede leer a mano.
String encodeBackup(BackupData data) =>
    const JsonEncoder.withIndent('  ').convert(backupToJson(data));

// ------------------------------------------------------------------ Importar

/// Migraciones de formato: cada entrada convierte un JSON de la versión
/// [key] a la versión [key] + 1, así los respaldos viejos se siguen
/// pudiendo importar. Para un formatVersion 7 se agrega `6: _v6ToV7`.
final Map<int, Map<String, Object?> Function(Map<String, Object?>)>
_migrations = {1: _v1ToV2, 2: _v2ToV3, 3: _v3ToV4, 4: _v4ToV5, 5: _v5ToV6};

/// v1 no tenía recordatorios: todos quedan apagados y sin horas.
Map<String, Object?> _v1ToV2(Map<String, Object?> json) => _addToHabits(
  json,
  version: 2,
  fields: {'reminderEnabled': false, 'reminderTimes': <String>[]},
);

/// v2 no tenía mensaje propio: todos usan el genérico.
Map<String, Object?> _v2ToV3(Map<String, Object?> json) =>
    _addToHabits(json, version: 3, fields: {'reminderMessage': null});

/// v3 no tenía momento del día: todos quedan en "cualquier hora".
Map<String, Object?> _v3ToV4(Map<String, Object?> json) =>
    _addToHabits(json, version: 4, fields: {'timeOfDay': 'anyTime'});

/// v4 no guardaba horas de cumplimiento ni fecha de archivado.
Map<String, Object?> _v4ToV5(Map<String, Object?> json) {
  final v5 = _addToHabits(json, version: 5, fields: {'archivedAt': null});
  return {
    ...v5,
    'logs': _withFields(v5['logs'], {'completedAt': null}),
  };
}

/// v5 no tenía retos ni medallas. Sin la marca interna, al importar se dan en
/// silencio las medallas que ya merece el historial.
Map<String, Object?> _v5ToV6(Map<String, Object?> json) => {
  ...json,
  'formatVersion': 6,
  'challenges': <Object?>[],
  'achievements': <Object?>[],
};

/// Agrega [fields] a cada hábito y sube el formato a [version].
/// Si un hábito no es un objeto se deja igual (la validación lo reporta).
Map<String, Object?> _addToHabits(
  Map<String, Object?> json, {
  required int version,
  required Map<String, Object?> fields,
}) {
  return {
    ...json,
    'formatVersion': version,
    'habits': _withFields(json['habits'], fields),
  };
}

/// [items] con [fields] en cada objeto. Lo que no tenga la forma esperada se
/// deja igual (la validación lo reporta).
Object? _withFields(Object? items, Map<String, Object?> fields) => items is List
    ? [
        for (final i in items)
          if (i is Map<String, Object?>) {...i, ...fields} else i,
      ]
    : items;

/// Lleva [json] (versión [from]) hasta [backupFormatVersion].
Map<String, Object?> _migrate(Map<String, Object?> json, int from) {
  var current = json;
  for (var v = from; v < backupFormatVersion; v++) {
    final step = _migrations[v];
    if (step == null) {
      throw BackupFormatException(BackupErrorCode.unsupportedVersion, '$from');
    }
    current = step(current);
  }
  return current;
}

/// Lee y valida un respaldo completo. Lanza [BackupFormatException] ante
/// cualquier problema; si regresa, los datos se pueden insertar tal cual.
BackupData decodeBackup(String source) {
  final Object? root;
  try {
    root = jsonDecode(source);
  } on FormatException {
    throw const BackupFormatException(BackupErrorCode.invalidJson);
  }
  if (root is! Map<String, Object?>) {
    throw const BackupFormatException(BackupErrorCode.invalidJson);
  }
  if (root['app'] != backupAppId) {
    throw const BackupFormatException(BackupErrorCode.wrongApp);
  }
  final version = root['formatVersion'];
  if (version is! int || version < 1 || version > backupFormatVersion) {
    throw BackupFormatException(BackupErrorCode.unsupportedVersion, '$version');
  }

  final json = _migrate(root, version);
  final r = _Reader(json, '');
  final exportedAt = r.dateTime('exportedAt');

  final habits = <Habit>[];
  final habitIds = <int>{};
  for (final (i, h) in r.list('habits').indexed) {
    final hr = _Reader.of(h, 'habits[$i]');
    final habit = Habit(
      id: hr.integer('id'),
      name: hr.string('name', minLength: 1, maxLength: 60),
      color: hr.integer('color'),
      icon: hr.string('icon'),
      type: hr.enumByName('type', HabitType.values),
      target: hr.integer('target'),
      unit: hr.nullableString('unit'),
      period: hr.enumByName('period', HabitPeriod.values),
      sortOrder: hr.integer('sortOrder'),
      archived: hr.boolean('archived'),
      createdAt: hr.dateTime('createdAt'),
      reminderEnabled: hr.boolean('reminderEnabled'),
      reminderTimes: encodeReminderTimes(hr.reminderTimes('reminderTimes')),
      reminderMessage: hr.reminderMessage('reminderMessage'),
      timeOfDay: hr.enumByName('timeOfDay', HabitMoment.values),
      archivedAt: hr.nullableDateTime('archivedAt'),
    );
    if (!habitIds.add(habit.id)) {
      throw BackupFormatException(BackupErrorCode.duplicate, 'habits[$i].id');
    }
    habits.add(habit);
  }

  final logs = <HabitLog>[];
  final logIds = <int>{};
  final habitDays = <(int, String)>{};
  for (final (i, l) in r.list('logs').indexed) {
    final lr = _Reader.of(l, 'logs[$i]');
    final log = HabitLog(
      id: lr.integer('id'),
      habitId: lr.integer('habitId'),
      day: lr.day('day'),
      value: lr.integer('value', min: 0),
      completedAt: lr.nullableDateTime('completedAt'),
    );
    if (!habitIds.contains(log.habitId)) {
      throw BackupFormatException(
        BackupErrorCode.orphanLog,
        'logs[$i].habitId=${log.habitId}',
      );
    }
    if (!logIds.add(log.id)) {
      throw BackupFormatException(BackupErrorCode.duplicate, 'logs[$i].id');
    }
    if (!habitDays.add((log.habitId, log.day))) {
      throw BackupFormatException(BackupErrorCode.duplicate, 'logs[$i].day');
    }
    logs.add(log);
  }

  final challenges = <Challenge>[];
  final challengeIds = <int>{};
  for (final (i, c) in r.list('challenges').indexed) {
    final cr = _Reader.of(c, 'challenges[$i]');
    final challenge = Challenge(
      id: cr.integer('id'),
      habitId: cr.nullableInteger('habitId'),
      durationDays: cr.integer('durationDays', min: 1),
      period: cr.enumByName('period', HabitPeriod.values),
      startDate: cr.day('startDate'),
      status: cr.enumByName('status', ChallengeStatus.values),
      endedAt: cr.nullableDateTime('endedAt'),
      reviewed: cr.boolean('reviewed'),
      createdAt: cr.dateTime('createdAt'),
    );
    final habitId = challenge.habitId;
    if (habitId != null && !habitIds.contains(habitId)) {
      throw BackupFormatException(
        BackupErrorCode.invalidField,
        'challenges[$i].habitId=$habitId',
      );
    }
    if (!challengeIds.add(challenge.id)) {
      throw BackupFormatException(
        BackupErrorCode.duplicate,
        'challenges[$i].id',
      );
    }
    challenges.add(challenge);
  }

  final achievements = <Achievement>[];
  final achievementKeys = <String>{};
  for (final (i, a) in r.list('achievements').indexed) {
    final ar = _Reader.of(a, 'achievements[$i]');
    final achievement = Achievement(
      key: ar.string('key', minLength: 1),
      unlockedAt: ar.dateTime('unlockedAt'),
      seen: ar.boolean('seen'),
      habitName: ar.nullableString('habitName'),
    );
    if (!achievementKeys.add(achievement.key)) {
      throw BackupFormatException(
        BackupErrorCode.duplicate,
        'achievements[$i].key',
      );
    }
    achievements.add(achievement);
  }

  return BackupData(
    exportedAt: exportedAt,
    habits: habits,
    logs: logs,
    challenges: challenges,
    achievements: achievements,
  );
}

/// Lector con validación de tipos que reporta la ruta del campo que falla.
class _Reader {
  final Map<String, Object?> _map;
  final String _path;

  _Reader(this._map, this._path);

  factory _Reader.of(Object? value, String path) {
    if (value is! Map<String, Object?>) {
      throw BackupFormatException(BackupErrorCode.invalidField, path);
    }
    return _Reader(value, path);
  }

  String _p(String key) => _path.isEmpty ? key : '$_path.$key';

  Never _fail(String key) =>
      throw BackupFormatException(BackupErrorCode.invalidField, _p(key));

  int integer(String key, {int? min}) {
    final v = _map[key];
    if (v is! int || (min != null && v < min)) _fail(key);
    return v;
  }

  /// Entero o null (la clave debe existir).
  int? nullableInteger(String key) {
    if (!_map.containsKey(key)) _fail(key);
    return _map[key] == null ? null : integer(key);
  }

  bool boolean(String key) {
    final v = _map[key];
    if (v is! bool) _fail(key);
    return v;
  }

  String string(String key, {int minLength = 0, int? maxLength}) {
    final v = _map[key];
    if (v is! String ||
        v.length < minLength ||
        (maxLength != null && v.length > maxLength)) {
      _fail(key);
    }
    return v;
  }

  /// Obligatorio pero puede ser null (la clave debe existir).
  String? nullableString(String key) {
    if (!_map.containsKey(key)) _fail(key);
    final v = _map[key];
    if (v != null && v is! String) _fail(key);
    return v as String?;
  }

  T enumByName<T extends Enum>(String key, List<T> values) {
    final v = _map[key];
    for (final e in values) {
      if (e.name == v) return e;
    }
    _fail(key);
  }

  DateTime dateTime(String key) {
    final v = _map[key];
    if (v is! String) _fail(key);
    final d = DateTime.tryParse(v);
    if (d == null) _fail(key);
    return d.toLocal();
  }

  /// Fecha o null (la clave debe existir).
  DateTime? nullableDateTime(String key) =>
      nullableString(key) == null ? null : dateTime(key);

  /// "yyyy-MM-dd" de una fecha real (rechaza "2026-02-30" o "2026-1-5").
  String day(String key) {
    final v = _map[key];
    if (v is! String || !RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(v)) {
      _fail(key);
    }
    if (dayKey(parseDayKey(v)) != v) _fail(key);
    return v;
  }

  /// Lista de "HH:mm" válidas, sin repetir y con máximo [maxReminderTimes].
  List<ReminderTime> reminderTimes(String key) {
    final raw = list(key);
    if (raw.length > maxReminderTimes) _fail(key);
    final times = <ReminderTime>{};
    for (final (i, v) in raw.indexed) {
      final t = v is String ? ReminderTime.tryParse(v) : null;
      if (t == null || !times.add(t)) _fail('$key[$i]');
    }
    return times.toList();
  }

  /// Texto o null (la clave debe existir), con máximo
  /// [maxReminderMessageLength] caracteres.
  String? reminderMessage(String key) {
    final v = nullableString(key);
    if (v != null && v.characters.length > maxReminderMessageLength) _fail(key);
    return normalizeReminderMessage(v);
  }

  List<Object?> list(String key) {
    final v = _map[key];
    if (v is! List<Object?>) _fail(key);
    return v;
  }
}
