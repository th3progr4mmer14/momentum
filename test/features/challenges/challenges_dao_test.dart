import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:momentum/core/database/app_database.dart';
import 'package:momentum/features/challenges/data/challenges_dao.dart';
import 'package:momentum/features/challenges/data/tables.dart';
import 'package:momentum/features/challenges/domain/medals.dart';
import 'package:momentum/features/habits/data/tables.dart';
import 'package:momentum/shared/utils/day_key.dart';

void main() {
  late AppDatabase db;
  late ChallengesDao dao;
  DateTime dec(int d) => DateTime(2026, 12, d);
  final today = dec(19);

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    dao = db.challengesDao;
  });
  tearDown(() => db.close());

  Future<int> newHabit(
    String name, {
    int created = 1,
    HabitPeriod period = HabitPeriod.daily,
  }) => db.habitsDao.createHabit(
    HabitsCompanion.insert(
      name: name,
      color: 1,
      icon: 'read',
      type: HabitType.check,
      period: period,
      createdAt: Value(dec(created)),
    ),
  );

  Future<void> mark(int id, Iterable<int> days, {int value = 1}) async {
    for (final d in days) {
      await db.habitsDao.setValue(id, dayKey(dec(d)), value);
    }
  }

  Future<int?> start(
    int? habitId, {
    int from = 19,
    int length = 7,
    HabitPeriod period = HabitPeriod.daily,
  }) => dao.start(
    habitId: habitId,
    length: length,
    period: period,
    startDate: dec(from),
  );

  Future<Challenge> challenge(int id) =>
      (db.select(db.challenges)..where((c) => c.id.equals(id))).getSingle();

  /// Medallas (sin la marca interna) -> vista.
  Future<Map<String, bool>> medals() async => {
    for (final a in await db.select(db.achievements).get())
      if (Medal.parse(a.key) != null) a.key: a.seen,
  };

  /// Primera evaluación de una BD vacía: deja la marca interna.
  Future<void> firstRun() async =>
      expect(await dao.evaluate(dec(1)), 0, reason: 'no había historial');

  group('empezar y abandonar', () {
    test('uno activo por hábito y uno global', () async {
      final a = await newHabit('A');
      final b = await newHabit('B');
      expect(await start(a), isNotNull);
      expect(await start(a, length: 30), isNull);
      expect(await start(b), isNotNull);
      final global = await start(null);
      expect(global, isNotNull);
      expect(await start(null), isNull);

      await dao.abandon(global!);
      final c = await challenge(global);
      expect(c.status, ChallengeStatus.abandoned);
      expect(c.endedAt, isNotNull);
      expect(await start(null), isNotNull);
      expect(await db.select(db.challenges).get(), hasLength(4));
    });

    test('borrar un hábito borra sus retos, no sus medallas', () async {
      await firstRun();
      final id = await newHabit('Leer');
      await mark(id, [18, 19]);
      await start(id, from: 18, length: 2);
      await dao.evaluate(today);
      await start(id);
      final before = await medals();
      expect(before, contains('challenge_habit_${id}_2'));

      await db.habitsDao.deleteHabit(id);
      expect(await db.select(db.challenges).get(), isEmpty);
      expect(await medals(), before);
      await dao.evaluate(today);
      expect(await medals(), before);
      final medal = (await db.select(db.achievements).get()).firstWhere(
        (a) => a.key.startsWith('challenge_'),
      );
      expect(medal.habitName, 'Leer');
    });

    test('archivar el hábito cierra su reto sin darlo por fallido', () async {
      final id = await newHabit('A');
      final c = (await start(id))!;
      await db.habitsDao.archiveHabit(id);
      await dao.evaluate(today);
      expect((await challenge(c)).status, ChallengeStatus.abandoned);
    });
  });

  group('evaluar', () {
    test('completado: estado, fecha y medallas sin ver', () async {
      await firstRun();
      final id = await newHabit('A', created: 17);
      final c = (await start(id, from: 17, length: 3))!;
      await mark(id, [17, 18]);
      await dao.evaluate(today);
      expect((await challenge(c)).status, ChallengeStatus.active);

      await mark(id, [19]);
      expect(await dao.evaluate(today), 0);
      final done = await challenge(c);
      expect(done.status, ChallengeStatus.completed);
      expect(done.endedAt, today);
      expect(await medals(), {
        firstHabitKey: false,
        firstPerfectDayKey: false,
        firstChallengeKey: false,
        'streak_3': false,
        'challenge_habit_${id}_3': false,
      });
    });

    test('idempotente: ni medallas repetidas ni vuelve lo visto', () async {
      await firstRun();
      final id = await newHabit('A', created: 18);
      await start(id, from: 18, length: 2);
      await mark(id, [18, 19]);
      await dao.evaluate(today);
      final first = await db.select(db.achievements).get();
      await dao.markSeen(first.map((a) => a.key));

      for (var i = 0; i < 3; i++) {
        expect(await dao.evaluate(today), 0);
      }
      // Desmarcar y volver a marcar tampoco la repite.
      await mark(id, [19], value: 0);
      await dao.evaluate(today);
      await mark(id, [19]);
      await dao.evaluate(dec(20));
      final after = await db.select(db.achievements).get();
      expect(after.map((a) => a.key), first.map((a) => a.key));
      expect(after.every((a) => a.seen), isTrue);
    });

    test('completar dos veces el mismo reto da dos medallas', () async {
      await firstRun();
      final id = await newHabit('A');
      await mark(id, [16, 17, 18, 19]);
      await start(id, from: 16, length: 2);
      await dao.evaluate(today);
      await start(id, from: 18, length: 2);
      await dao.evaluate(today);
      expect(
        (await medals()).keys,
        containsAll(['challenge_habit_${id}_2', 'challenge_habit_${id}_2_2']),
      );
    });

    test('fallido: con el día que faltó', () async {
      final id = await newHabit('A');
      final c = (await start(id, from: 14, length: 30))!;
      await mark(id, [14, 15, 17, 18]);
      await dao.evaluate(today);
      final failed = await challenge(c);
      expect(failed.status, ChallengeStatus.failed);
      expect(failed.endedAt, dec(16));
      expect(failed.reviewed, isFalse);
      expect((await medals()).keys.where((k) => k.contains('chall')), isEmpty);
    });

    test(
      'registrar el día olvidado revive el reto, si no lo cerraste',
      () async {
        final id = await newHabit('A');
        final c = (await start(id, from: 14, length: 30))!;
        await mark(id, [14, 15, 17, 18]);
        await dao.evaluate(today);
        await mark(id, [16]);
        await dao.evaluate(today);
        final back = await challenge(c);
        expect(back.status, ChallengeStatus.active);
        expect(back.endedAt, isNull);

        await mark(id, [16], value: 0);
        await dao.evaluate(today);
        await dao.review(c);
        await mark(id, [16]);
        await dao.evaluate(today);
        expect((await challenge(c)).status, ChallengeStatus.failed);
      },
    );

    test('un fallido no revive si ya hay otro activo', () async {
      final id = await newHabit('A');
      final old = (await start(id, from: 17, length: 30))!;
      await dao.evaluate(today);
      await start(id);
      await mark(id, [17, 18]);
      await dao.evaluate(today);
      expect((await challenge(old)).status, ChallengeStatus.failed);
    });

    test('semanal: la semana en curso no lo corta', () async {
      const weekly = HabitPeriod.weekly;
      final id = await newHabit('Gym', period: weekly);
      final c = (await start(id, from: 7, length: 2, period: weekly))!;
      await mark(id, [9]);
      await dao.evaluate(today);
      expect((await challenge(c)).status, ChallengeStatus.active);
      await mark(id, [19]);
      await dao.evaluate(today);
      expect((await challenge(c)).status, ChallengeStatus.completed);
      expect(await medals(), contains('challenge_habit_${id}_2w'));
    });

    test('global: exige todos los diarios activos', () async {
      final a = await newHabit('A');
      final b = await newHabit('B');
      await newHabit('Semanal', period: HabitPeriod.weekly);
      final c = (await start(null, from: 17, length: 3))!;
      await mark(a, [17, 18, 19]);
      await mark(b, [17, 18]);
      await dao.evaluate(today);
      expect((await challenge(c)).status, ChallengeStatus.active);
      await mark(b, [19]);
      await dao.evaluate(today);
      expect((await challenge(c)).status, ChallengeStatus.completed);
      expect(await medals(), contains('challenge_global_3'));
    });

    test('global: un día incompleto lo corta', () async {
      final a = await newHabit('A');
      await newHabit('B');
      final c = (await start(null, from: 18, length: 7))!;
      await mark(a, [18, 19]);
      await dao.evaluate(today);
      final failed = await challenge(c);
      expect(failed.status, ChallengeStatus.failed);
      expect(failed.endedAt, dec(18));
    });
  });

  test('primera vez: da lo ya ganado como visto, con su fecha', () async {
    final id = await newHabit('Leer');
    await mark(id, [for (var d = 5; d <= 18; d++) d]);

    final count = await dao.evaluate(today);
    final all = await medals();
    expect(
      all.keys,
      unorderedEquals([
        firstHabitKey,
        firstPerfectDayKey,
        'streak_3',
        'streak_7',
        'streak_14',
        'habit_streak_7',
      ]),
    );
    expect(count, all.length);
    expect(all.values, everyElement(isTrue));
    final streak = (await db.select(db.achievements).get()).firstWhere(
      (a) => a.key == 'streak_7',
    );
    expect(streak.unlockedAt, dec(11));

    // La siguiente ya no avisa; y lo nuevo sí se celebra.
    expect(await dao.evaluate(today), 0);
    await start(id, from: 18, length: 2);
    await mark(id, [19]);
    expect(await dao.evaluate(today), 0);
    expect((await medals())['challenge_habit_${id}_2'], isFalse);
  });
}
