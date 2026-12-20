import 'package:drift/drift.dart';

/// Tipo de hábito: cómo se registra el progreso.
enum HabitType {
  check, //    sí/no            -> despertar temprano
  count, //    contador          -> 8 vasos de agua, 200 páginas
  duration, // minutos           -> estudiar 180 min
}

/// Cada cuánto se evalúa la meta.
enum HabitPeriod { daily, weekly }

/// Los hábitos que creas (agua, leer, correr...).
class Habits extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get name => text().withLength(min: 1, max: 60)();
  IntColumn get color => integer()(); // ARGB, ej. 0xFF90CAF9
  TextColumn get icon => text()(); // key del icono, ej. "water"
  TextColumn get type => textEnum<HabitType>()();
  IntColumn get target => integer().withDefault(const Constant(1))();
  TextColumn get unit => text().nullable()(); // "vasos", "páginas", "min"
  TextColumn get period => textEnum<HabitPeriod>()();
  IntColumn get sortOrder => integer().withDefault(const Constant(0))();
  BoolColumn get archived => boolean().withDefault(const Constant(false))();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
}

/// Progreso: UNA fila por hábito por día, y se le va sumando.
class HabitLogs extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get habitId =>
      integer().references(Habits, #id, onDelete: KeyAction.cascade)();
  TextColumn get day => text()(); // "2026-12-19"
  IntColumn get value => integer().withDefault(const Constant(0))();

  @override
  List<Set<Column>> get uniqueKeys => [
    {habitId, day},
  ];
}
