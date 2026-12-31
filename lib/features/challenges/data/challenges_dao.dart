import 'package:drift/drift.dart';

import '../../../core/database/app_database.dart';
import '../../../shared/utils/day_key.dart';
import '../../habits/data/tables.dart';
import '../../habits/domain/day_completion.dart';
import '../../habits/domain/habit_stats.dart';
import '../domain/challenge_progress.dart';
import '../domain/medals.dart';
import 'tables.dart';

part 'challenges_dao.g.dart';

@DriftAccessor(tables: [Habits, HabitLogs, Challenges, Achievements])
class ChallengesDao extends DatabaseAccessor<AppDatabase>
    with _$ChallengesDaoMixin {
  ChallengesDao(super.attachedDatabase);

  /// Todos, del más nuevo al más viejo.
  Stream<List<Challenge>> watchChallenges() =>
      (select(challenges)..orderBy([(c) => OrderingTerm.desc(c.id)])).watch();

  Stream<List<Achievement>> watchAchievements() =>
      (select(achievements)..orderBy([
            (a) => OrderingTerm.desc(a.unlockedAt),
            (a) => OrderingTerm.asc(a.key),
          ]))
          .watch();

  /// Empieza un reto. Regresa null, sin crear nada, si ya hay uno activo
  /// para ese hábito (o uno global, con [habitId] null).
  Future<int?> start({
    required int? habitId,
    required int length,
    required HabitPeriod period,
    required DateTime startDate,
  }) => transaction(() async {
    final all = await select(challenges).get();
    if (_hasActive(all, habitId)) return null;
    return into(challenges).insert(
      ChallengesCompanion.insert(
        habitId: Value(habitId),
        durationDays: length,
        period: period,
        startDate: dayKey(startDate),
        status: ChallengeStatus.active,
      ),
    );
  });

  static bool _hasActive(List<Challenge> all, int? habitId) => all.any(
    (c) => c.status == ChallengeStatus.active && c.habitId == habitId,
  );

  Future<void> abandon(int id, {DateTime? now}) =>
      (update(challenges)..where(
            (c) =>
                c.id.equals(id) & c.status.equalsValue(ChallengeStatus.active),
          ))
          .write(
            ChallengesCompanion(
              status: const Value(ChallengeStatus.abandoned),
              endedAt: Value(now ?? DateTime.now()),
            ),
          );

  /// Cierra el aviso de un reto fallido.
  Future<void> review(int id) =>
      (update(challenges)..where((c) => c.id.equals(id))).write(
        const ChallengesCompanion(reviewed: Value(true)),
      );

  Future<void> markSeen(Iterable<String> keys) =>
      (update(achievements)..where((a) => a.key.isIn(keys))).write(
        const AchievementsCompanion(seen: Value(true)),
      );

  /// Actualiza los retos y da las medallas que falten. Se puede llamar las
  /// veces que sea: solo escribe si algo cambió, y nunca quita una medalla.
  ///
  /// La primera vez da en silencio (seen) lo que ya se había ganado con el
  /// historial, y regresa cuántas fueron. Después regresa 0.
  Future<int> evaluate(DateTime today, {DateTime? now}) =>
      transaction(() async {
        final clock = now ?? DateTime.now();
        final allHabits = await select(habits).get();
        final values = <int, DayValues>{};
        for (final log in await select(habitLogs).get()) {
          (values[log.habitId] ??= {})[log.day] = log.value;
        }
        final all = await select(challenges).get();
        final keys = {for (final a in await select(achievements).get()) a.key};
        final firstRun = !keys.contains(historyCheckedKey);

        final byId = {for (final h in allHabits) h.id: h};
        final stats = {
          for (final h in allHabits)
            h.id: HabitStats(
              type: h.type,
              period: h.period,
              target: h.target,
              createdAt: h.createdAt,
              logs: values[h.id] ?? const {},
              today: today,
            ),
        };
        final active = [
          for (final h in allHabits)
            if (!h.archived) stats[h.id]!,
        ];

        final toUnlock = <String, Earned>{};
        for (final (i, c) in all.indexed) {
          final wasActive = c.status == ChallengeStatus.active;
          // Un fallido sin revisar se vuelve a mirar: si registras el día que
          // olvidaste marcar, el reto sigue.
          final retry = c.status == ChallengeStatus.failed && !c.reviewed;
          if (!wasActive && !retry) continue;

          final habit = byId[c.habitId];
          // Sin hábito que medir (archivado, o cambió de diario a semanal).
          if (c.habitId != null &&
              (habit == null || habit.archived || habit.period != c.period)) {
            if (wasActive) await abandon(c.id, now: clock);
            continue;
          }
          final progress = ChallengeProgress.of(
            start: parseDayKey(c.startDate),
            length: c.durationDays,
            period: c.period,
            today: today,
            isDone: habit == null
                ? (day) => dayCompletion(active, day).isPerfect
                : stats[habit.id]!.isPeriodCompleted,
          );
          final status = progress.isCompleted
              ? ChallengeStatus.completed
              : progress.isFailed
              ? ChallengeStatus.failed
              : ChallengeStatus.active;
          final end = challengeEnd(
            parseDayKey(c.startDate),
            c.durationDays,
            c.period,
          );
          final endedAt = switch (status) {
            ChallengeStatus.completed => end.isAfter(today) ? today : end,
            ChallengeStatus.failed => progress.failedOn,
            _ => null,
          };
          if (status == c.status && endedAt == c.endedAt) continue;
          if (retry &&
              status != ChallengeStatus.failed &&
              _hasActive(all, c.habitId)) {
            continue; // ya empezó otro
          }

          final updated = c.copyWith(status: status, endedAt: Value(endedAt));
          all[i] = updated;
          await update(challenges).replace(updated);
          if (status == ChallengeStatus.completed) {
            final key = challengeMedalKey(
              habitId: c.habitId,
              length: c.durationDays,
              period: c.period,
              taken: {...keys, ...toUnlock.keys},
            );
            final earned = (on: endedAt!, habitName: habit?.name);
            toUnlock[key] = earned;
            toUnlock.putIfAbsent(firstChallengeKey, () => earned);
          }
        }

        toUnlock.addAll(
          earnedMedals([
            for (final h in allHabits)
              (name: h.name, stats: stats[h.id]!, active: !h.archived),
          ], today),
        );
        toUnlock.removeWhere((key, _) => keys.contains(key));

        for (final MapEntry(:key, value: earned) in toUnlock.entries) {
          await into(achievements).insert(
            AchievementsCompanion.insert(
              key: key,
              unlockedAt: earned.on == today ? clock : earned.on,
              seen: Value(firstRun),
              habitName: Value(earned.habitName),
            ),
          );
        }
        if (firstRun) {
          await into(achievements).insert(
            AchievementsCompanion.insert(
              key: historyCheckedKey,
              unlockedAt: clock,
              seen: const Value(true),
            ),
          );
        }
        return firstRun ? toUnlock.length : 0;
      });
}
