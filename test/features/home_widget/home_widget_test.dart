import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui';

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:momentum/core/database/app_database.dart';
import 'package:momentum/core/database/database_providers.dart';
import 'package:momentum/core/providers/providers.dart';
import 'package:momentum/features/habits/data/tables.dart';
import 'package:momentum/features/habits/domain/habit_stats.dart';
import 'package:momentum/features/habits/presentation/habit_style.dart';
import 'package:momentum/features/habits/presentation/providers/habits_controller.dart';
import 'package:momentum/features/home_widget/data/home_widget_store.dart';
import 'package:momentum/features/home_widget/presentation/home_widget_sync.dart';
import 'package:momentum/features/home_widget/presentation/widget_payload.dart';
import 'package:momentum/l10n/app_localizations.dart';

class FakeStore implements HomeWidgetStore {
  final saved = <String>[];
  Object? error;

  @override
  Future<void> save(String json) async {
    if (error case final e?) throw e;
    saved.add(json);
  }

  @override
  Stream<void> get taps => const Stream.empty();
}

typedef Json = Map<String, Object?>;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() => initializeDateFormatting());

  /// Sábado; su semana va del lun 14 al dom 20.
  final saturday = DateTime(2026, 12, 19);

  Habit habit(
    int id,
    String name, {
    HabitType type = HabitType.check,
    HabitPeriod period = HabitPeriod.daily,
    int target = 1,
    String? unit,
    String icon = 'water',
    int color = 0xFF3D8BFF,
    HabitMoment moment = HabitMoment.anyTime,
    DateTime? createdAt,
  }) => Habit(
    id: id,
    name: name,
    color: color,
    icon: icon,
    type: type,
    target: target,
    unit: unit,
    period: period,
    sortOrder: id,
    archived: false,
    createdAt: createdAt ?? DateTime(2026, 12, 14),
    reminderEnabled: false,
    reminderTimes: '[]',
    timeOfDay: moment,
  );

  Json payload(
    List<Habit> habits,
    Map<int, DayValues> logs, {
    DateTime? today,
    String lang = 'es',
  }) =>
      // Ida y vuelta: lo que se prueba es lo que lee Swift.
      jsonDecode(
            jsonEncode(
              widgetPayload(
                l: lookupAppLocalizations(Locale(lang)),
                habits: habits,
                logs: logs,
                today: today ?? saturday,
              ),
            ),
          )
          as Json;

  List<Json> days(Json p) => (p['days']! as List).cast<Json>();
  List<Json> items(Json day) => (day['habits']! as List).cast<Json>();
  List<Json> week(Json day) => (day['week']! as List).cast<Json>();

  group('JSON', () {
    test('hoy: racha, % y los datos de cada hábito', () {
      final p = payload(
        [
          habit(
            1,
            'Agua',
            type: HabitType.count,
            target: 8,
            unit: 'vasos',
            color: 0xFF5B8DEF, // de la paleta vieja: se traduce
          ),
          habit(2, 'Correr', type: HabitType.duration, target: 45, icon: 'run'),
          habit(3, 'Meditar', icon: 'meditate'),
        ],
        {
          1: {'2026-12-17': 8, '2026-12-18': 9, '2026-12-19': 3},
          2: {'2026-12-17': 45, '2026-12-18': 45, '2026-12-19': 90},
          3: {'2026-12-17': 1, '2026-12-18': 1, '2026-12-19': 1},
        },
      );
      expect(p['version'], widgetPayloadVersion);
      expect(p['title'], 'Hoy');
      final d = days(p).first;
      expect(d['day'], '2026-12-19');
      expect(d['streak'], 2, reason: 'hoy pendiente no la rompe');
      expect((d['done'], d['total'], d['percent']), (2, 3, 66));
      expect(d['summary'], '2 de 3 completados');
      // Los pendientes primero.
      expect(items(d).first, {
        'id': 1,
        'name': 'Agua',
        'icon': 'drop.fill',
        'color': '#3D8BFF',
        'progress': 3,
        'goal': 8,
        'text': '3/8 vasos',
        'done': false,
      });
      expect(items(d)[1]['icon'], 'figure.run');
      expect(items(d)[1]['text'], '1h 30m/45m');
      expect(items(d)[1]['done'], true);
      expect(items(d)[2]['text'], 'Hecho');
    });

    test('la tira: % de cada día, hoy y los días futuros', () {
      final p = payload(
        [habit(1, 'A'), habit(2, 'B')],
        {
          1: {'2026-12-14': 1, '2026-12-15': 1, '2026-12-19': 1},
          2: {'2026-12-14': 1},
        },
      );
      final w = week(days(p).first);
      expect(w.map((d) => d['label']).join(), 'LMXJVSD');
      expect(w.map((d) => d['number']), [14, 15, 16, 17, 18, 19, 20]);
      expect(w.map((d) => d['percent']), [100, 50, 0, 0, 0, 50, 0]);
      expect(w.indexWhere((d) => d['today'] == true), 5);
      expect(w.where((d) => d['future'] == true).single['number'], 20);
    });

    test('mañana sin registrar nada: progreso en cero y la racha sigue', () {
      final p = payload(
        [habit(1, 'A')],
        {
          1: {'2026-12-18': 1, '2026-12-19': 1},
        },
      );
      expect(days(p), hasLength(widgetDaysAhead + 1));
      expect(days(p).map((d) => d['streak']), [2, 2, 0, 0, 0, 0, 0, 0]);
      expect(days(p).map((d) => d['percent']), [100, 0, 0, 0, 0, 0, 0, 0]);
      expect(items(days(p)[1]).single['done'], false);
    });

    test('un semanal conserva la semana y se reinicia el lunes', () {
      final p = payload(
        [
          habit(1, 'Gym', period: HabitPeriod.weekly, target: 2),
          habit(2, 'Agua'),
        ],
        {
          1: {'2026-12-15': 1, '2026-12-17': 1},
        },
      );
      final [sat, sun, mon, ...] = days(p);
      Json gym(Json d) => items(d).singleWhere((i) => i['id'] == 1);
      expect((gym(sat)['text'], gym(sat)['done']), ('2/2 días', true));
      expect(gym(sun)['done'], true);
      expect((gym(mon)['text'], gym(mon)['done']), ('0/2 días', false));
      expect(sat['total'], 1, reason: 'el % solo cuenta los diarios');
      expect(week(mon).first['number'], 21);
    });

    test('cambio de año: la tira cruza al 1 de enero', () {
      final p = payload(
        [habit(1, 'A')],
        {
          1: {'2026-12-31': 1},
        },
        today: DateTime(2026, 12, 31),
      );
      expect(days(p)[1]['day'], '2027-01-01');
      expect(days(p)[1]['streak'], 1);
      expect(week(days(p)[1]).map((d) => d['number']), [
        28,
        29,
        30,
        31,
        1,
        2,
        3,
      ]);
    });

    test('orden: por momento del día, los cumplidos al final', () {
      final p = payload(
        [
          habit(1, 'Cualquier'),
          habit(2, 'Noche', moment: HabitMoment.evening),
          habit(3, 'Mañana hecho', moment: HabitMoment.morning),
          habit(4, 'Mañana', moment: HabitMoment.morning),
        ],
        {
          3: {'2026-12-19': 1},
        },
      );
      expect(items(days(p).first).map((i) => i['id']), [4, 2, 1, 3]);
    });

    test('sin hábitos, y en inglés', () {
      final p = payload([], {}, lang: 'en');
      expect(p['title'], 'Today');
      expect(p['empty'], 'Create your first habit in Momentum');
      final d = days(p).first;
      expect((d['streak'], d['percent']), (0, 0));
      expect(items(d), isEmpty);
    });

    test('99.5% no se muestra como 100', () {
      final habits = [for (var i = 1; i <= 200; i++) habit(i, 'H$i')];
      final p = payload(habits, {
        for (var i = 1; i < 200; i++) i: {'2026-12-19': 1},
      });
      expect(days(p).first['percent'], 99);
    });

    test('cada icono de la app tiene su SF Symbol', () {
      expect(habitSymbols.keys, habitIcons.keys);
      expect(habitSymbolFor('no-existe'), 'checkmark.circle.fill');
    });

    test('el grupo y las claves son los mismos en Dart y en Swift', () {
      final swift = File(
        'ios/MomentumWidget/MomentumWidget.swift',
      ).readAsStringSync();
      for (final v in [widgetAppGroup, widgetDataKey, widgetKind]) {
        expect(swift, contains('"$v"'));
      }
      for (final f in [
        'ios/Runner/Runner.entitlements',
        'ios/MomentumWidget/MomentumWidget.entitlements',
      ]) {
        expect(File(f).readAsStringSync(), contains(widgetAppGroup));
      }
    });
  });

  group('sincronización', () {
    late AppDatabase db;
    late FakeStore store;
    late ProviderContainer c;
    var today = saturday;

    setUp(() async {
      SharedPreferences.setMockInitialValues({'settings_lang': 'es'});
      final prefs = await SharedPreferences.getInstance();
      today = saturday;
      db = AppDatabase(NativeDatabase.memory());
      store = FakeStore();
      c = ProviderContainer(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          sharedPreferencesProvider.overrideWithValue(prefs),
          todayProvider.overrideWith((ref) => today),
          homeWidgetStoreProvider.overrideWithValue(store),
        ],
      );
      c.listen(homeWidgetSyncProvider, (_, _) {});
    });
    tearDown(() async {
      c.dispose();
      await db.close();
    });

    Json last() => days(jsonDecode(store.saved.last) as Json).first;

    Future<void> until(bool Function() done) async {
      for (var i = 0; i < 200 && !done(); i++) {
        await Future<void>.delayed(const Duration(milliseconds: 5));
      }
      expect(done(), isTrue);
    }

    Future<int> create(String name) => db.habitsDao.createHabit(
      HabitsCompanion.insert(
        name: name,
        color: 0xFF3D8BFF,
        icon: 'water',
        type: HabitType.count,
        period: HabitPeriod.daily,
        target: const Value(2),
        createdAt: Value(DateTime(2026, 12)),
      ),
    );

    test('crear, registrar, archivar y cambiar de día lo actualizan', () async {
      await until(() => store.saved.isNotEmpty);
      expect(items(last()), isEmpty);

      final id = await create('Agua');
      await until(() => items(last()).length == 1);

      await db.habitsDao.addProgress(id, '2026-12-19', 2);
      await until(() => last()['percent'] == 100);
      expect(last()['streak'], 1);

      today = DateTime(2026, 12, 20);
      c.invalidate(todayProvider);
      await until(() => last()['day'] == '2026-12-20');
      expect((last()['percent'], last()['streak']), (0, 1));

      await db.habitsDao.archiveHabit(id);
      await until(() => items(last()).isEmpty);
    });

    test('lo mismo no se guarda dos veces; un error se reintenta', () async {
      final w = HomeWidgetWriter(store);
      w
        ..write('a')
        ..write('b')
        ..write('c');
      await w.idle;
      expect(store.saved.where((s) => s.length == 1), ['c']);
      w.write('c');
      await w.idle;
      expect(store.saved.where((s) => s == 'c'), hasLength(1));

      store.error = StateError('sin App Group');
      w.write('d');
      await w.idle;
      store.error = null;
      w.write('d');
      await w.idle;
      expect(store.saved.last, 'd');
    });
  });
}
