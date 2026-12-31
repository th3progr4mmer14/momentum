// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'challenges_dao.dart';

// ignore_for_file: type=lint
mixin _$ChallengesDaoMixin on DatabaseAccessor<AppDatabase> {
  $HabitsTable get habits => attachedDatabase.habits;
  $HabitLogsTable get habitLogs => attachedDatabase.habitLogs;
  $ChallengesTable get challenges => attachedDatabase.challenges;
  $AchievementsTable get achievements => attachedDatabase.achievements;
  ChallengesDaoManager get managers => ChallengesDaoManager(this);
}

class ChallengesDaoManager {
  final _$ChallengesDaoMixin _db;
  ChallengesDaoManager(this._db);
  $$HabitsTableTableManager get habits =>
      $$HabitsTableTableManager(_db.attachedDatabase, _db.habits);
  $$HabitLogsTableTableManager get habitLogs =>
      $$HabitLogsTableTableManager(_db.attachedDatabase, _db.habitLogs);
  $$ChallengesTableTableManager get challenges =>
      $$ChallengesTableTableManager(_db.attachedDatabase, _db.challenges);
  $$AchievementsTableTableManager get achievements =>
      $$AchievementsTableTableManager(_db.attachedDatabase, _db.achievements);
}
