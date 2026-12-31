import '../../../l10n/app_localizations.dart';
import '../../habits/data/tables.dart';
import '../../habits/presentation/widgets/habit_streak_badge.dart';
import '../domain/medals.dart';

/// Nombre corto de una medalla.
String medalTitle(AppLocalizations l, Medal m) => switch (m.category) {
  MedalCategory.streak => l.medalStreakTitle(l.habitStreakDays(m.value)),
  MedalCategory.habitStreak => l.medalHabitStreakTitle(
    l.habitStreakDays(m.value),
  ),
  MedalCategory.challenge => l.challengeTitle(_length(l, m)),
  MedalCategory.total => l.medalTotalTitle(m.value),
  MedalCategory.first => switch (m.key) {
    firstHabitKey => l.medalFirstHabitTitle,
    firstPerfectDayKey => l.medalFirstPerfectDayTitle,
    _ => l.medalFirstChallengeTitle,
  },
};

String _length(AppLocalizations l, Medal m) => habitStreakText(
  l,
  m.weekly ? HabitPeriod.weekly : HabitPeriod.daily,
  m.value,
);

/// Lo que se hizo para ganarla: "30 días seguidos sin fallar Tomar agua".
String medalEarned(AppLocalizations l, Medal m, String? habitName) {
  final length = _length(l, m);
  return switch (m.category) {
    MedalCategory.streak => l.medalGlobalEarned(length),
    MedalCategory.habitStreak || MedalCategory.challenge =>
      habitName == null
          ? l.medalGlobalEarned(length)
          : l.medalHabitEarned(length, habitName),
    MedalCategory.total => l.medalTotalEarned(m.value),
    MedalCategory.first => switch (m.key) {
      firstHabitKey => l.medalFirstHabitEarned,
      firstPerfectDayKey => l.medalFirstPerfectDayEarned,
      _ => l.medalFirstChallengeEarned,
    },
  };
}

/// Cómo ganarla.
String medalGoal(AppLocalizations l, Medal m) => switch (m.category) {
  MedalCategory.streak => l.medalStreakGoal(l.habitStreakDays(m.value)),
  MedalCategory.habitStreak => l.medalHabitStreakGoal(
    l.habitStreakDays(m.value),
  ),
  MedalCategory.challenge => l.medalFirstChallengeGoal,
  MedalCategory.total => l.medalTotalGoal(m.value),
  MedalCategory.first => switch (m.key) {
    firstHabitKey => l.medalFirstHabitGoal,
    firstPerfectDayKey => l.medalFirstPerfectDayGoal,
    _ => l.medalFirstChallengeGoal,
  },
};

/// "Faltan 4 días" / "Faltan 33"; null en las primeras veces.
String? medalLeft(AppLocalizations l, LockedMedal m) => switch (m.left) {
  null => null,
  final left when m.medal.category == MedalCategory.total => l.medalLeftLogs(
    left,
  ),
  final left => l.challengeLeftDays(left),
};
