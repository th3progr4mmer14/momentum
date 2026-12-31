import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../habits/presentation/providers/habit_stats_providers.dart';
import '../../habits/presentation/providers/habits_controller.dart';
import '../../reminders/presentation/providers/reminder_providers.dart';
import '../../settings/presentation/providers/settings_controller.dart';
import '../data/home_widget_store.dart';
import 'widget_payload.dart';

final homeWidgetStoreProvider = Provider<HomeWidgetStore>(
  (ref) => IosHomeWidgetStore(),
);

/// Guarda de uno en uno y siempre lo más reciente (varios +1 seguidos no se
/// pisan), y solo si algo cambió.
class HomeWidgetWriter {
  final HomeWidgetStore _store;

  HomeWidgetWriter(this._store);

  String? _saved;
  String? _pending;
  Future<void>? _running;

  void write(String json) {
    _pending = json;
    _running ??= _drain();
  }

  /// Termina cuando no queda nada por guardar (útil en tests).
  Future<void> get idle => _running ?? Future.value();

  Future<void> _drain() async {
    // Cede el turno: si terminara sin esperar nada, `_running` se asignaría
    // después del finally y ya no se volvería a guardar. De paso junta los
    // cambios que llegan en el mismo instante.
    await Future<void>.value();
    try {
      while (_pending != null) {
        final json = _pending!;
        _pending = null;
        if (json == _saved) continue;
        try {
          await _store.save(json);
          _saved = json;
        } catch (e) {
          // Sin widget la app sigue igual; se reintenta con el próximo cambio.
          debugPrint('No se pudo actualizar el widget: $e');
        }
      }
    } finally {
      _running = null;
    }
  }
}

final homeWidgetWriterProvider = Provider<HomeWidgetWriter>(
  (ref) => HomeWidgetWriter(ref.watch(homeWidgetStoreProvider)),
);

/// Actualiza los widgets cada vez que cambian los hábitos, el progreso (o se
/// importa un respaldo), el día o el idioma. La app lo escucha desde que
/// arranca.
final homeWidgetSyncProvider = Provider<void>((ref) {
  final habits = ref.watch(activeHabitsProvider).value;
  final logs = ref.watch(habitLogsIndexProvider).value;
  final today = ref.watch(todayProvider);
  final language = ref.watch(
    settingsControllerProvider.select((s) => s.languageCode),
  );
  if (habits == null || logs == null) return;
  ref
      .read(homeWidgetWriterProvider)
      .write(
        jsonEncode(
          widgetPayload(
            l: reminderLocalizations(language),
            habits: habits,
            logs: logs,
            today: today,
          ),
        ),
      );
});
