import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../features/habits/data/habits_dao.dart';
import 'app_database.dart';

/// Una sola instancia de la BD para toda la app.
final appDatabaseProvider = Provider<AppDatabase>((ref) {
  final db = AppDatabase();
  ref.onDispose(db.close);
  return db;
});

final habitsDaoProvider = Provider<HabitsDao>(
  (ref) => ref.watch(appDatabaseProvider).habitsDao,
);
