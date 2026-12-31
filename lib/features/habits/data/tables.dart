import 'package:drift/drift.dart';

/// Tipo de hábito: cómo se registra el progreso.
enum HabitType {
  check, //    sí/no            -> despertar temprano
  count, //    contador          -> 8 vasos de agua, 200 páginas
  duration, // minutos           -> estudiar 180 min
}

/// Cada cuánto se evalúa la meta.
enum HabitPeriod { daily, weekly }

/// Momento del día en que se hace el hábito (agrupa la lista). El orden de
/// los valores es el orden de las secciones.
enum HabitMoment { morning, afternoon, evening, anyTime }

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

  // ---- v2: recordatorios ----
  BoolColumn get reminderEnabled =>
      boolean().withDefault(const Constant(false))();

  /// Horas "HH:mm" como texto JSON, p. ej. '["08:00","20:30"]' (máx. 5).
  /// Se lee y escribe con domain/reminder_times.dart.
  TextColumn get reminderTimes => text().withDefault(const Constant('[]'))();

  // ---- v3: mensaje propio ----
  /// Cuerpo de la notificación; null = el genérico según tipo y periodo.
  /// Máx. 80 caracteres, que valida el formulario (contando un emoji como
  /// uno; withLength contaría unidades UTF-16 y rechazaría textos válidos).
  TextColumn get reminderMessage => text().nullable()();

  // ---- v4: momento del día ----
  TextColumn get timeOfDay =>
      textEnum<HabitMoment>().withDefault(const Constant('anyTime'))();

  // ---- v5: cuándo se archivó ----
  /// null si está activo, o si se archivó antes de la v5 (sin fecha).
  DateTimeColumn get archivedAt => dateTime().nullable()();
}

/// Progreso: UNA fila por hábito por día, y se le va sumando.
class HabitLogs extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get habitId =>
      integer().references(Habits, #id, onDelete: KeyAction.cascade)();
  TextColumn get day => text()(); // "2026-12-19"
  IntColumn get value => integer().withDefault(const Constant(0))();

  // ---- v5: hora en que se cumplió ----
  /// Cuándo alcanzó la meta del día (ver HabitsDao). null si no la ha
  /// alcanzado, si volvió a bajar de ella, o en registros previos a la v5.
  DateTimeColumn get completedAt => dateTime().nullable()();

  @override
  List<Set<Column>> get uniqueKeys => [
    {habitId, day},
  ];
}
