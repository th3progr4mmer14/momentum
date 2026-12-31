import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart' hide isNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:momentum/core/database/app_database.dart';
import 'package:momentum/features/backup/data/backup_service.dart';
import 'package:momentum/features/backup/domain/backup_format.dart';
import 'package:momentum/features/backup/domain/backup_reminder.dart';
import 'package:momentum/features/challenges/data/tables.dart';
import 'package:momentum/features/habits/data/tables.dart';

void main() {
  late AppDatabase source;
  late AppDatabase target;
  late Directory tmp;
  var clock = DateTime(2026, 12, 20, 9, 30);

  BackupService serviceFor(AppDatabase db) => BackupService(
    db,
    tempDir: () async => Directory('${tmp.path}/tmp').create(recursive: true),
    documentsDir: () async =>
        Directory('${tmp.path}/docs').create(recursive: true),
    now: () => clock,
  );

  Future<List<Habit>> habitsOf(AppDatabase db) =>
      (db.select(db.habits)..orderBy([(h) => OrderingTerm.asc(h.id)])).get();

  Future<List<HabitLog>> logsOf(AppDatabase db) =>
      (db.select(db.habitLogs)..orderBy([(l) => OrderingTerm.asc(l.id)])).get();

  /// 3 hábitos (uno archivado, ids con hueco) y sus logs.
  Future<void> seed(AppDatabase db) async {
    final dao = db.habitsDao;
    final agua = await dao.createHabit(
      HabitsCompanion.insert(
        name: 'Agua',
        color: 0xFF5B8DEF,
        icon: 'water',
        type: HabitType.count,
        period: HabitPeriod.daily,
        target: const Value(8),
        unit: const Value('vasos'),
        sortOrder: const Value(0),
        createdAt: Value(DateTime(2026, 3, 4, 5, 6, 7)),
        reminderEnabled: const Value(true),
        reminderTimes: const Value('["08:00","20:30"]'),
        reminderMessage: const Value('¿Ya tomaste agua, papu? 💧'),
        timeOfDay: const Value(HabitMoment.evening),
      ),
    );
    final borrar = await dao.createHabit(
      HabitsCompanion.insert(
        name: 'Temporal',
        color: 1,
        icon: 'star',
        type: HabitType.check,
        period: HabitPeriod.daily,
      ),
    );
    final estudiar = await dao.createHabit(
      HabitsCompanion.insert(
        name: 'Estudiar',
        color: 0xFFEF6C57,
        icon: 'study',
        type: HabitType.duration,
        period: HabitPeriod.weekly,
        target: const Value(180),
        sortOrder: const Value(1),
        createdAt: Value(DateTime(2025, 11, 30, 23, 59, 59)),
      ),
    );
    await dao.archiveHabit(estudiar, now: DateTime(2026, 6, 7, 8, 9, 10));
    await dao.deleteHabit(borrar); // deja un hueco en los ids
    await dao.addProgress(
      agua,
      '2026-12-18',
      8,
      now: DateTime(2026, 12, 18, 21, 5, 30),
    );
    await dao.addProgress(agua, '2026-12-19', 3);
    await dao.addProgress(estudiar, '2026-01-05', 45);
    await dao.setValue(estudiar, '2026-01-06', 0);

    // Un reto por estado y las medallas del historial.
    final retos = db.challengesDao;
    final day = DateTime(2026, 12, 18);
    Future<int?> start(int? habitId, HabitPeriod period) => retos.start(
      habitId: habitId,
      length: 7,
      period: period,
      startDate: day,
    );
    await start(agua, HabitPeriod.daily);
    final weekly = await start(estudiar, HabitPeriod.weekly);
    await retos.abandon(weekly!, now: DateTime(2026, 12, 18, 7, 8, 9));
    await start(null, HabitPeriod.daily);
    await retos.evaluate(DateTime(2026, 12, 19), now: DateTime(2026, 12, 19));
  }

  Future<List<Challenge>> challengesOf(AppDatabase db) => (db.select(
    db.challenges,
  )..orderBy([(c) => OrderingTerm.asc(c.id)])).get();

  Future<List<Achievement>> achievementsOf(AppDatabase db) => (db.select(
    db.achievements,
  )..orderBy([(a) => OrderingTerm.asc(a.key)])).get();

  setUp(() async {
    source = AppDatabase(NativeDatabase.memory());
    target = AppDatabase(NativeDatabase.memory());
    tmp = await Directory.systemTemp.createTemp('momentum_backup_test');
    clock = DateTime(2026, 12, 20, 9, 30);
  });

  tearDown(() async {
    await source.close();
    await target.close();
    await tmp.delete(recursive: true);
  });

  group('ida y vuelta', () {
    test('exportar -> importar en BD vacía deja datos idénticos', () async {
      await seed(source);
      final json = await serviceFor(source).exportJson();

      final svc = serviceFor(target);
      await svc.importReplacing(svc.parse(json));

      final habits = await habitsOf(target);
      expect(habits, await habitsOf(source));
      expect(await logsOf(target), await logsOf(source));
      final challenges = await challengesOf(target);
      expect(challenges, await challengesOf(source));
      expect(challenges.map((c) => (c.habitId, c.status)), [
        (1, ChallengeStatus.active),
        (3, ChallengeStatus.abandoned),
        (null, ChallengeStatus.active),
      ]);
      final medals = await achievementsOf(target);
      expect(medals, await achievementsOf(source));
      expect(medals.map((a) => a.key), contains('first_perfect_day'));

      // Ids originales (con hueco), archivado, enums y fechas.
      expect(habits.map((h) => h.id), [1, 3]);
      final estudiar = habits.last;
      expect(estudiar.archived, isTrue);
      expect(estudiar.type, HabitType.duration);
      expect(estudiar.period, HabitPeriod.weekly);
      expect(estudiar.unit, isNull);
      expect(estudiar.createdAt, DateTime(2025, 11, 30, 23, 59, 59));
      expect(habits.first.reminderEnabled, isTrue);
      expect(habits.first.reminderTimes, '["08:00","20:30"]');
      expect(habits.first.reminderMessage, '¿Ya tomaste agua, papu? 💧');
      expect(habits.last.reminderMessage, isNull);
      expect(habits.first.timeOfDay, HabitMoment.evening);
      expect(habits.last.timeOfDay, HabitMoment.anyTime);
      expect(habits.first.archivedAt, isNull);
      expect(habits.last.archivedAt, DateTime(2026, 6, 7, 8, 9, 10));
      final logs = await logsOf(target);
      expect(logs[0].completedAt, DateTime(2026, 12, 18, 21, 5, 30));
      expect(logs[1].completedAt, isNull);

      // Los logs siguen apuntando a sus hábitos (y el cascade sigue vivo).
      await target.habitsDao.deleteHabit(3);
      expect((await logsOf(target)).map((l) => l.habitId).toSet(), {1});
    });

    test('formato del JSON', () async {
      await seed(source);
      final map =
          jsonDecode(await serviceFor(source).exportJson())
              as Map<String, Object?>;

      expect(map['app'], 'momentum');
      expect(map['formatVersion'], 6);
      expect(
        DateTime.parse(map['exportedAt']! as String).toLocal(),
        DateTime(2026, 12, 20, 9, 30),
      );
      final habits = (map['habits']! as List).cast<Map<String, Object?>>();
      expect(habits.first['type'], 'count');
      expect(habits.first['period'], 'daily');
      expect(habits.first['unit'], 'vasos');
      expect(habits.last['unit'], isNull);
      expect(habits.last['archived'], true);
      expect(habits.first['createdAt'], endsWith('Z'));
      expect(habits.first['reminderEnabled'], true);
      expect(habits.first['reminderTimes'], ['08:00', '20:30']);
      expect(habits.first['reminderMessage'], '¿Ya tomaste agua, papu? 💧');
      expect(habits.last, containsPair('reminderMessage', null));
      expect(habits.first['timeOfDay'], 'evening');
      expect(habits.last['timeOfDay'], 'anyTime');
      expect(habits.last['reminderEnabled'], false);
      expect(habits.last['reminderTimes'], isEmpty);
      final logs = (map['logs']! as List).cast<Map<String, Object?>>();
      expect(logs.first, {
        'id': 1,
        'habitId': 1,
        'day': '2026-12-18',
        'value': 8,
        'completedAt': DateTime(
          2026,
          12,
          18,
          21,
          5,
          30,
        ).toUtc().toIso8601String(),
      });
      expect(logs[1], containsPair('completedAt', null));
      expect(habits.first, containsPair('archivedAt', null));
      expect(habits.last['archivedAt'], endsWith('Z'));
    });

    test('importar reemplaza todo (no mezcla)', () async {
      await seed(source);
      final json = await serviceFor(source).exportJson();

      await target.habitsDao.createHabit(
        HabitsCompanion.insert(
          name: 'Viejo',
          color: 1,
          icon: 'star',
          type: HabitType.check,
          period: HabitPeriod.daily,
        ),
      );
      final svc = serviceFor(target);
      await svc.importReplacing(svc.parse(json));

      expect((await habitsOf(target)).map((h) => h.name), ['Agua', 'Estudiar']);
    });

    test('el nombre del archivo exportado lleva la fecha', () async {
      final file = await serviceFor(source).writeExportFile();
      expect(file.uri.pathSegments.last, 'momentum-backup-2026-12-20.json');
      expect(file.existsSync(), isTrue);
    });
  });

  group('archivos inválidos', () {
    late String valid;
    late List<Habit> habitsBefore;
    late List<HabitLog> logsBefore;

    setUp(() async {
      await seed(source);
      valid = await serviceFor(source).exportJson();
      await seed(target);
      habitsBefore = await habitsOf(target);
      logsBefore = await logsOf(target);
    });

    /// Igual que la UI: valida, y solo si pasa, importa.
    Future<void> tryImport(String json) async {
      final svc = serviceFor(target);
      await svc.importReplacing(svc.parse(json));
    }

    String edit(void Function(Map<String, Object?> m) change) {
      final m = jsonDecode(valid) as Map<String, Object?>;
      change(m);
      return jsonEncode(m);
    }

    Future<void> expectRejected(String json, BackupErrorCode code) async {
      await expectLater(
        tryImport(json),
        throwsA(
          isA<BackupFormatException>().having((e) => e.code, 'code', code),
        ),
      );
      expect(await habitsOf(target), habitsBefore);
      expect(await logsOf(target), logsBefore);
      // Ni siquiera se llegó a crear un respaldo de seguridad.
      expect(Directory('${tmp.path}/docs/backups').existsSync(), isFalse);
    }

    test('JSON roto', () async {
      await expectRejected('{"app": "momentum", ', BackupErrorCode.invalidJson);
      await expectRejected('[1, 2, 3]', BackupErrorCode.invalidJson);
    });

    test('otra app', () async {
      await expectRejected(
        edit((m) => m['app'] = 'otra'),
        BackupErrorCode.wrongApp,
      );
    });

    test('formatVersion desconocido', () async {
      await expectRejected(
        edit((m) => m['formatVersion'] = 7),
        BackupErrorCode.unsupportedVersion,
      );
      await expectRejected(
        edit((m) => m['formatVersion'] = '1'),
        BackupErrorCode.unsupportedVersion,
      );
    });

    test('log huérfano', () async {
      await expectRejected(
        edit((m) => ((m['logs']! as List).first as Map)['habitId'] = 99),
        BackupErrorCode.orphanLog,
      );
    });

    test('campos faltantes o con tipo equivocado', () async {
      Map<String, Object?> firstHabit(Map<String, Object?> m) =>
          (m['habits']! as List).first as Map<String, Object?>;

      for (final change in <void Function(Map<String, Object?>)>[
        (m) => firstHabit(m).remove('name'),
        (m) => firstHabit(m)['name'] = '',
        (m) => firstHabit(m)['type'] = 'timer',
        (m) => firstHabit(m)['target'] = '8',
        (m) => firstHabit(m)['archived'] = 0,
        (m) => firstHabit(m)['createdAt'] = 'ayer',
        (m) => firstHabit(m).remove('unit'),
        (m) => ((m['logs']! as List).first as Map)['day'] = '2026-02-30',
        (m) => ((m['logs']! as List).first as Map)['value'] = -1,
        (m) => m.remove('logs'),
        (m) => m['exportedAt'] = 5,
        (m) => firstHabit(m)['reminderEnabled'] = 'sí',
        (m) => firstHabit(m)['reminderMessage'] = 5,
        (m) => firstHabit(m)['reminderMessage'] = 'a' * 81,
        (m) => firstHabit(m).remove('reminderMessage'),
        (m) => firstHabit(m).remove('timeOfDay'),
        (m) => firstHabit(m)['timeOfDay'] = 'midnight',
        (m) => firstHabit(m).remove('archivedAt'),
        (m) => m.remove('challenges'),
        (m) => m.remove('achievements'),
        (m) => ((m['challenges']! as List).first as Map)['status'] = 'won',
        (m) => ((m['challenges']! as List).first as Map)['habitId'] = 99,
        (m) => ((m['challenges']! as List).first as Map).remove('habitId'),
        (m) => ((m['challenges']! as List).first as Map)['durationDays'] = 0,
        (m) => ((m['achievements']! as List).first as Map)['seen'] = 1,
        (m) => ((m['logs']! as List).first as Map).remove('completedAt'),
        (m) => ((m['logs']! as List).first as Map)['completedAt'] = 'ayer',
        (m) => ((m['logs']! as List).first as Map)['completedAt'] = 8,
        (m) => firstHabit(m)['reminderTimes'] = ['8:00'],
        (m) => firstHabit(m)['reminderTimes'] = ['25:00'],
        (m) => firstHabit(m)['reminderTimes'] = ['08:00', '08:00'],
        (m) => firstHabit(m)['reminderTimes'] = [
          '06:00',
          '07:00',
          '08:00',
          '09:00',
          '10:00',
          '11:00',
        ],
      ]) {
        await expectRejected(edit(change), BackupErrorCode.invalidField);
      }
    });

    test('datos repetidos', () async {
      await expectRejected(
        edit((m) {
          final logs = m['logs']! as List;
          logs.add({...(logs.first as Map), 'id': 999});
        }),
        BackupErrorCode.duplicate,
      );
      for (final list in ['challenges', 'achievements']) {
        await expectRejected(
          edit((m) => (m[list]! as List).add((m[list]! as List).first)),
          BackupErrorCode.duplicate,
        );
      }
    });
  });

  test('mensaje de 80 emojis: cuenta caracteres, no unidades UTF-16', () async {
    await seed(source);
    final message = '💪' * 80;
    final habit = (await habitsOf(source)).first;
    await source.habitsDao.updateHabit(
      habit.copyWith(reminderMessage: Value(message)),
    );
    final svc = serviceFor(target);
    await svc.importReplacing(svc.parse(await serviceFor(source).exportJson()));
    expect((await habitsOf(target)).first.reminderMessage, message);
  });

  /// Los logs como los escribían las versiones anteriores a la 5.
  List<Map<String, Object?>> oldLogs(Map<String, Object?> json) => [
    for (final l in (json['logs']! as List).cast<Map<String, Object?>>())
      {...l}..remove('completedAt'),
  ];

  /// Lo que queda al importarlos: los mismos logs, sin hora.
  Future<List<HabitLog>> untimedLogs() async => [
    for (final l in await logsOf(source))
      l.copyWith(completedAt: const Value(null)),
  ];

  test(
    'formatVersion 5 (sin retos): las medallas llegan sin celebrar',
    () async {
      await seed(source);
      await seed(target); // lo que había se reemplaza
      final v5 =
          (jsonDecode(await serviceFor(source).exportJson())
                as Map<String, Object?>)
            ..['formatVersion'] = 5
            ..remove('challenges')
            ..remove('achievements');

      final svc = serviceFor(target);
      await svc.importReplacing(svc.parse(jsonEncode(v5)));
      expect(await habitsOf(target), await habitsOf(source));
      expect(await logsOf(target), await logsOf(source));
      expect(await challengesOf(target), isEmpty);
      expect(await achievementsOf(target), isEmpty);

      final count = await target.challengesDao.evaluate(DateTime(2026, 12, 19));
      expect(count, greaterThan(0));
      expect((await achievementsOf(target)).every((a) => a.seen), isTrue);
    },
  );

  test('formatVersion 4 (sin horas ni fecha de archivado)', () async {
    await seed(source);
    final latest =
        jsonDecode(await serviceFor(source).exportJson())
            as Map<String, Object?>;
    final v4 = {
      ...latest,
      'formatVersion': 4,
      'habits': [
        for (final h
            in (latest['habits']! as List).cast<Map<String, Object?>>())
          {...h}..remove('archivedAt'),
      ],
      'logs': oldLogs(latest),
    };

    final svc = serviceFor(target);
    await svc.importReplacing(svc.parse(jsonEncode(v4)));

    expect(await habitsOf(target), [
      for (final h in await habitsOf(source))
        h.copyWith(archivedAt: const Value(null)),
    ]);
    expect(await logsOf(target), await untimedLogs());
  });

  test(
    'formatVersion 3 (sin momento del día): queda "cualquier hora"',
    () async {
      await seed(source);
      final latest =
          jsonDecode(await serviceFor(source).exportJson())
              as Map<String, Object?>;
      final v3 = {
        ...latest,
        'formatVersion': 3,
        'logs': oldLogs(latest),
        'habits': [
          for (final h
              in (latest['habits']! as List).cast<Map<String, Object?>>())
            {...h}
              ..remove('timeOfDay')
              ..remove('archivedAt'),
        ],
      };

      final svc = serviceFor(target);
      await svc.importReplacing(svc.parse(jsonEncode(v3)));

      expect(await habitsOf(target), [
        for (final h in await habitsOf(source))
          h.copyWith(
            timeOfDay: HabitMoment.anyTime,
            archivedAt: const Value(null),
          ),
      ]);
      expect(await logsOf(target), await untimedLogs());
    },
  );

  test('formatVersion 2 (sin mensaje): conserva los recordatorios', () async {
    await seed(source);
    final latest =
        jsonDecode(await serviceFor(source).exportJson())
            as Map<String, Object?>;
    final v2 = {
      ...latest,
      'formatVersion': 2,
      'logs': oldLogs(latest),
      'habits': [
        for (final h
            in (latest['habits']! as List).cast<Map<String, Object?>>())
          {...h}
            ..remove('reminderMessage')
            ..remove('timeOfDay')
            ..remove('archivedAt'),
      ],
    };

    final svc = serviceFor(target);
    await svc.importReplacing(svc.parse(jsonEncode(v2)));

    expect(await habitsOf(target), [
      for (final h in await habitsOf(source))
        h.copyWith(
          reminderMessage: const Value(null),
          timeOfDay: HabitMoment.anyTime,
          archivedAt: const Value(null),
        ),
    ]);
    expect(await logsOf(target), await untimedLogs());
  });

  group('formatVersion 1 (sin recordatorios)', () {
    test('importa bien y deja los recordatorios apagados', () async {
      await seed(source);
      final latest =
          jsonDecode(await serviceFor(source).exportJson())
              as Map<String, Object?>;
      // Así se veía un respaldo de la fase 5.
      final v1 = {
        ...latest,
        'formatVersion': 1,
        'logs': oldLogs(latest),
        'habits': [
          for (final h
              in (latest['habits']! as List).cast<Map<String, Object?>>())
            {...h}
              ..remove('reminderEnabled')
              ..remove('reminderTimes')
              ..remove('reminderMessage')
              ..remove('timeOfDay')
              ..remove('archivedAt'),
        ],
      };

      final svc = serviceFor(target);
      await svc.importReplacing(svc.parse(jsonEncode(v1)));

      final imported = await habitsOf(target);
      final original = await habitsOf(source);
      expect(imported.map((h) => h.reminderEnabled), everyElement(isFalse));
      expect(imported.map((h) => h.reminderTimes), everyElement('[]'));
      // Todo lo demás, idéntico.
      expect(imported, [
        for (final h in original)
          h.copyWith(
            reminderEnabled: false,
            reminderTimes: '[]',
            reminderMessage: const Value(null),
            timeOfDay: HabitMoment.anyTime,
            archivedAt: const Value(null),
          ),
      ]);
      expect(await logsOf(target), await untimedLogs());
    });

    test('un v1 dañado se sigue rechazando con un error claro', () async {
      final v1 = jsonEncode({
        'app': 'momentum',
        'formatVersion': 1,
        'exportedAt': '2026-12-01T00:00:00.000Z',
        'habits': [
          {'id': 1, 'name': 'Agua'},
        ],
        'logs': <Object>[],
      });
      expect(
        () => serviceFor(target).parse(v1),
        throwsA(
          isA<BackupFormatException>().having(
            (e) => e.code,
            'code',
            BackupErrorCode.invalidField,
          ),
        ),
      );
    });
  });

  group('transacción y respaldo de seguridad', () {
    test('si falla una inserción a la mitad, rollback completo', () async {
      await seed(target);
      final habitsBefore = await habitsOf(target);
      final logsBefore = await logsOf(target);

      // Datos armados a mano (sin pasar por la validación): el segundo log
      // choca con el uniqueKey {habitId, day} cuando ya se borró todo y se
      // insertaron los hábitos y el primer log.
      final bad = BackupData(
        exportedAt: clock,
        habits: [habitsBefore.first.copyWith(name: 'Cambiado')],
        logs: [
          HabitLog(id: 50, habitId: 1, day: '2026-01-01', value: 1),
          HabitLog(id: 51, habitId: 1, day: '2026-01-01', value: 2),
        ],
      );

      await expectLater(
        serviceFor(target).replaceAll(bad),
        throwsA(isA<SqliteException>()),
      );
      expect(await habitsOf(target), habitsBefore);
      expect(await logsOf(target), logsBefore);
    });

    test('antes de importar guarda los datos actuales (máximo 3)', () async {
      await seed(source);
      final incoming = serviceFor(
        source,
      ).parse(await serviceFor(source).exportJson());
      await target.habitsDao.createHabit(
        HabitsCompanion.insert(
          name: 'Antes',
          color: 1,
          icon: 'star',
          type: HabitType.check,
          period: HabitPeriod.daily,
        ),
      );

      final svc = serviceFor(target);
      final first = await svc.importReplacing(incoming);
      final saved = decodeBackup(await first.readAsString());
      expect(saved.habits.single.name, 'Antes');

      for (var i = 1; i <= 4; i++) {
        clock = clock.add(Duration(minutes: i));
        await svc.importReplacing(incoming);
      }
      final files = Directory('${tmp.path}/docs/backups').listSync();
      expect(files, hasLength(maxSafetyBackups));
      // Se quedan los más recientes.
      expect(
        files.map((f) => f.uri.pathSegments.last),
        isNot(contains(first.uri.pathSegments.last)),
      );
    });
  });

  group('banner de respaldo', () {
    final today = DateTime(2026, 12, 20);

    test('nunca respaldado -> se muestra', () {
      expect(daysSinceBackup(null, today), isNull);
      expect(shouldShowBackupReminder(lastBackup: null, today: today), isTrue);
    });

    test('hace 3 días -> no se muestra', () {
      final last = DateTime(2026, 12, 17, 23, 50);
      expect(daysSinceBackup(last, today), 3);
      expect(shouldShowBackupReminder(lastBackup: last, today: today), isFalse);
    });

    test('hace 7 días -> todavía no; hace 8 -> sí', () {
      expect(
        shouldShowBackupReminder(
          lastBackup: DateTime(2026, 12, 13, 8),
          today: today,
        ),
        isFalse,
      );
      final last = DateTime(2026, 12, 12, 8);
      expect(daysSinceBackup(last, today), 8);
      expect(shouldShowBackupReminder(lastBackup: last, today: today), isTrue);
    });

    test('oculto hoy -> no se muestra; mañana vuelve', () {
      final dismissed = DateTime(2026, 12, 20, 7);
      expect(
        shouldShowBackupReminder(
          lastBackup: null,
          today: today,
          dismissedOn: dismissed,
        ),
        isFalse,
      );
      expect(
        shouldShowBackupReminder(
          lastBackup: null,
          today: DateTime(2026, 12, 21),
          dismissedOn: dismissed,
        ),
        isTrue,
      );
    });
  });
}
