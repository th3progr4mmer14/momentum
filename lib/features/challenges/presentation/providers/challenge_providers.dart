import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/database/app_database.dart';
import '../../../../core/database/database_providers.dart';
import '../../../../shared/utils/day_key.dart';
import '../../../habits/data/tables.dart';
import '../../../habits/domain/day_completion.dart';
import '../../../habits/domain/habit_stats.dart';
import '../../../habits/presentation/providers/habit_day_providers.dart';
import '../../../habits/presentation/providers/habit_stats_providers.dart';
import '../../../habits/presentation/providers/habits_controller.dart';
import '../../../stats/presentation/providers/stats_providers.dart';
import '../../data/challenges_dao.dart';
import '../../data/tables.dart';
import '../../domain/challenge_progress.dart';
import '../../domain/challenge_suggestions.dart';
import '../../domain/medals.dart';

final challengesDaoProvider = Provider<ChallengesDao>(
  (ref) => ref.watch(appDatabaseProvider).challengesDao,
);

final challengesProvider = StreamProvider<List<Challenge>>(
  (ref) => ref.watch(challengesDaoProvider).watchChallenges(),
);

final achievementsProvider = StreamProvider<List<Achievement>>(
  (ref) => ref.watch(challengesDaoProvider).watchAchievements(),
);

// ------------------------------------------------------------- Evaluación

/// Medallas que se ganaron con el historial y aún no se avisan (0 = nada).
class HistoryMedalsController extends Notifier<int> {
  @override
  int build() => 0;

  void add(int count) => state += count;
  void clear() => state = 0;
}

final historyMedalsProvider = NotifierProvider<HistoryMedalsController, int>(
  HistoryMedalsController.new,
);

/// Evalúa de una en una; los cambios seguidos (cada +1) se juntan.
class ChallengeEvaluator {
  final ChallengesDao _dao;
  final void Function(int count) _onHistoryMedals;

  ChallengeEvaluator(this._dao, this._onHistoryMedals);

  DateTime? _pending;
  Future<void>? _running;

  void request(DateTime today) {
    _pending = today;
    _running ??= _drain();
  }

  Future<void> _drain() async {
    try {
      while (_pending != null) {
        final today = _pending!;
        _pending = null;
        try {
          final count = await _dao.evaluate(today);
          if (count > 0) _onHistoryMedals(count);
        } catch (e, st) {
          debugPrint('No se pudieron evaluar los retos: $e\n$st');
        }
      }
    } finally {
      _running = null;
    }
  }
}

final _evaluatorProvider = Provider<ChallengeEvaluator>((ref) {
  var alive = true;
  ref.onDispose(() => alive = false);
  return ChallengeEvaluator(ref.watch(challengesDaoProvider), (count) {
    if (alive) ref.read(historyMedalsProvider.notifier).add(count);
  });
});

/// Evalúa al abrir la app y cada vez que cambian los hábitos, el progreso,
/// los retos, las medallas (al importar un respaldo) o el día.
final challengeSyncProvider = Provider<void>((ref) {
  final today = ref.watch(todayProvider);
  final ready = [
    ref.watch(allHabitsProvider),
    ref.watch(habitLogsProvider),
    ref.watch(challengesProvider),
    ref.watch(achievementsProvider),
  ].every((v) => v.hasValue);
  if (ready) ref.read(_evaluatorProvider).request(today);
});

// ------------------------------------------------------------------ Retos

/// Un reto con lo que hace falta para pintarlo.
class ChallengeView {
  final Challenge challenge;

  /// null en el reto global, o si el hábito está archivado (ver [isGlobal]).
  final Habit? habit;
  final String? habitName;
  final ChallengeProgress progress;

  const ChallengeView({
    required this.challenge,
    required this.habit,
    required this.habitName,
    required this.progress,
  });

  bool get isGlobal => challenge.habitId == null;
  DateTime get start => parseDayKey(challenge.startDate);

  /// Se puede volver a empezar (el hábito sigue activo).
  bool get canRestart => isGlobal || habit != null;

  int get failedAt =>
      failedPeriodNumber(start, challenge.endedAt ?? start, challenge.period);
}

final challengeViewsProvider = Provider<List<ChallengeView>>((ref) {
  final challenges = ref.watch(challengesProvider).value ?? const [];
  if (challenges.isEmpty) return const [];
  final habits = {
    for (final h in ref.watch(allHabitsProvider).value ?? const <Habit>[])
      h.id: h,
  };
  final stats = ref.watch(habitStatsMapProvider);
  final today = ref.watch(todayProvider);
  return [
    for (final c in challenges)
      if (c.habitId == null || habits.containsKey(c.habitId))
        ChallengeView(
          challenge: c,
          habit: switch (habits[c.habitId]) {
            final h? when !h.archived => h,
            _ => null,
          },
          habitName: habits[c.habitId]?.name,
          progress: ChallengeProgress.of(
            start: parseDayKey(c.startDate),
            length: c.durationDays,
            period: c.period,
            today: today,
            isDone: c.habitId == null
                ? (day) => dayCompletion(stats.values, day).isPerfect
                : (day) => stats[c.habitId]?.isPeriodCompleted(day) ?? false,
          ),
        ),
  ];
});

List<ChallengeView> _withStatus(Ref ref, Set<ChallengeStatus> status) => [
  for (final v in ref.watch(challengeViewsProvider))
    if (status.contains(v.challenge.status)) v,
];

final activeChallengesProvider = Provider<List<ChallengeView>>(
  (ref) => _withStatus(ref, const {ChallengeStatus.active}),
);

/// Completados y fallidos, el más reciente primero.
final challengeHistoryProvider = Provider<List<ChallengeView>>(
  (ref) =>
      _withStatus(ref, const {
        ChallengeStatus.completed,
        ChallengeStatus.failed,
      })..sort((a, b) {
        final x = a.challenge.endedAt ?? a.start;
        return (b.challenge.endedAt ?? b.start).compareTo(x);
      }),
);

/// Fallidos cuyo aviso no se ha cerrado.
final failedNoticesProvider = Provider<List<ChallengeView>>(
  (ref) => [
    for (final v in _withStatus(ref, const {ChallengeStatus.failed}))
      if (!v.challenge.reviewed) v,
  ],
);

/// Reto en curso de cada hábito, para su card: "Reto 12/30".
final habitChallengesProvider = Provider<Map<int, ChallengeProgress>>(
  (ref) => {
    for (final v in ref.watch(activeChallengesProvider))
      if (v.habit != null && v.progress.current > 0) v.habit!.id: v.progress,
  },
);

final challengeSuggestionsProvider = Provider<List<ChallengeSuggestion>>((ref) {
  final active = ref.watch(activeChallengesProvider);
  return suggestChallenges(
    habits: ref.watch(habitStatsMapProvider),
    busy: {for (final v in active) ?v.challenge.habitId},
    globalBusy: active.any((v) => v.isGlobal),
    today: ref.watch(todayProvider),
  );
});

// --------------------------------------------------------------- Medallas

typedef UnlockedMedal = ({Medal medal, Achievement achievement});

final unlockedMedalsProvider = Provider<List<UnlockedMedal>>(
  (ref) => [
    for (final a
        in ref.watch(achievementsProvider).value ?? const <Achievement>[])
      if (Medal.parse(a.key) case final m?) (medal: m, achievement: a),
  ],
);

final nextMedalsProvider = Provider<List<LockedMedal>>((ref) {
  final habits =
      ref.watch(statsHabitsProvider).value?.values ?? const Iterable.empty();
  final stats = <HabitStats>[for (final h in habits) h.stats];
  final active = ref.watch(habitStatsMapProvider).values;
  var habitStreak = 0;
  for (final s in active) {
    if (s.period == HabitPeriod.daily && s.currentStreak > habitStreak) {
      habitStreak = s.currentStreak;
    }
  }
  return nextMedals(
    unlocked: {
      for (final m in ref.watch(unlockedMedalsProvider)) m.achievement.key,
    },
    globalStreak: ref.watch(globalStreakProvider),
    habitStreak: habitStreak,
    completedLogs: completedLogDays([
      for (final s in stats) (name: '', stats: s, active: true),
    ]).length,
  );
});

/// Sin celebrar todavía, en el orden en que se muestran.
final unseenMedalsProvider = Provider<List<UnlockedMedal>>(
  (ref) => [
    for (final m in ref.watch(unlockedMedalsProvider))
      if (!m.achievement.seen) m,
  ]..sort((a, b) => Medal.compare(a.medal, b.medal)),
);

/// Punto en la pestaña Retos.
final challengesBadgeProvider = Provider<bool>(
  (ref) =>
      ref.watch(unseenMedalsProvider).isNotEmpty ||
      ref.watch(failedNoticesProvider).isNotEmpty,
);
