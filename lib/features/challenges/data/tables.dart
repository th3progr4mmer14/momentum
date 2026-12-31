import 'package:drift/drift.dart';

import '../../habits/data/tables.dart';

enum ChallengeStatus { active, completed, failed, abandoned }

/// Retos: cumplir un hábito (o todos) varios días o semanas seguidos.
class Challenges extends Table {
  IntColumn get id => integer().autoIncrement()();

  /// null = reto global de "días perfectos".
  IntColumn get habitId => integer().nullable().references(
    Habits,
    #id,
    onDelete: KeyAction.cascade,
  )();

  /// Días, o semanas si [period] es semanal.
  IntColumn get durationDays => integer()();

  /// Periodo del hábito al empezar: si luego se edita, el historial sigue
  /// diciendo "4 semanas" y no "4 días".
  TextColumn get period => textEnum<HabitPeriod>()();

  /// Primer día ("yyyy-MM-dd"). En semanales, el lunes de la primera semana.
  TextColumn get startDate => text()();
  TextColumn get status => textEnum<ChallengeStatus>()();

  /// Completado: su último día. Fallido: el día (o lunes) que no se cumplió.
  DateTimeColumn get endedAt => dateTime().nullable()();

  /// Fallido: ya se cerró su aviso (o se reintentó).
  BoolColumn get reviewed => boolean().withDefault(const Constant(false))();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
}

/// Medallas ganadas. No dependen de Habits: sobreviven si se borra el hábito.
class Achievements extends Table {
  /// "streak_30", "challenge_habit_12_30"... (ver domain/medals.dart).
  TextColumn get key => text()();
  DateTimeColumn get unlockedAt => dateTime()();

  /// Ya se mostró su celebración.
  BoolColumn get seen => boolean().withDefault(const Constant(false))();

  /// Nombre del hábito con el que se ganó, para describirla aunque se borre.
  TextColumn get habitName => text().nullable()();

  @override
  Set<Column> get primaryKey => {key};
}
