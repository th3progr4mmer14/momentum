import 'package:flutter/material.dart';

import '../../../l10n/app_localizations.dart';
import '../data/tables.dart';

/// Iconos disponibles para un hábito. En la BD se guarda la key.
/// Todos son IconData const (nada de codePoint dinámico) para que el
/// tree-shaking de la fuente de iconos siga funcionando.
const Map<String, IconData> habitIcons = {
  'water': Icons.water_drop,
  'run': Icons.directions_run,
  'walk': Icons.directions_walk,
  'read': Icons.menu_book,
  'study': Icons.school,
  'sleep': Icons.bedtime,
  'wake': Icons.alarm,
  'meditate': Icons.self_improvement,
  'stretch': Icons.accessibility_new,
  'gym': Icons.fitness_center,
  'bike': Icons.directions_bike,
  'healthy_food': Icons.restaurant,
  'journal': Icons.edit_note,
  'language': Icons.translate,
  'music': Icons.music_note,
  'code': Icons.code,
  'sun': Icons.wb_sunny,
  'heart': Icons.favorite,
  'check': Icons.check_circle,
  'star': Icons.star,
};

const String defaultHabitIcon = 'check';

/// Emoji de cada icono, para el título de las notificaciones (ahí no se
/// pueden usar IconData).
const Map<String, String> habitEmojis = {
  'water': '💧',
  'run': '🏃',
  'walk': '🚶',
  'read': '📖',
  'study': '🎓',
  'sleep': '😴',
  'wake': '⏰',
  'meditate': '🧘',
  'stretch': '🤸',
  'gym': '🏋️',
  'bike': '🚴',
  'healthy_food': '🥗',
  'journal': '📝',
  'language': '🗣️',
  'music': '🎵',
  'code': '💻',
  'sun': '☀️',
  'heart': '❤️',
  'check': '✅',
  'star': '⭐',
};

/// SF Symbol de cada icono, para los widgets de iOS (todos existen en iOS 17).
const Map<String, String> habitSymbols = {
  'water': 'drop.fill',
  'run': 'figure.run',
  'walk': 'figure.walk',
  'read': 'book.fill',
  'study': 'graduationcap.fill',
  'sleep': 'moon.zzz.fill',
  'wake': 'alarm.fill',
  'meditate': 'figure.mind.and.body',
  'stretch': 'figure.flexibility',
  'gym': 'dumbbell.fill',
  'bike': 'figure.outdoor.cycle',
  'healthy_food': 'fork.knife',
  'journal': 'square.and.pencil',
  'language': 'character.bubble.fill',
  'music': 'music.note',
  'code': 'chevron.left.forwardslash.chevron.right',
  'sun': 'sun.max.fill',
  'heart': 'heart.fill',
  'check': 'checkmark.circle.fill',
  'star': 'star.fill',
};

String habitSymbolFor(String key) =>
    habitSymbols[key] ?? habitSymbols[defaultHabitIcon]!;

String habitEmojiFor(String key) =>
    habitEmojis[key] ?? habitEmojis[defaultHabitIcon]!;

/// Icono de una key; si la key ya no existe cae en el icono por defecto.
IconData habitIconFor(String key) =>
    habitIcons[key] ?? habitIcons[defaultHabitIcon]!;

/// Paleta de 12 colores vivos. Todos aguantan texto en tinta encima (la card
/// cumplida es del color sólido).
const List<Color> habitColors = [
  Color(0xFF3D8BFF), // azul
  Color(0xFF8274FF), // índigo
  Color(0xFFBE68FF), // morado
  Color(0xFFFF5CA8), // rosa
  Color(0xFFFF6257), // coral
  Color(0xFFFF8A2B), // naranja
  Color(0xFFFFC22E), // ámbar
  Color(0xFFA3E635), // lima
  Color(0xFF2FD37A), // verde
  Color(0xFF1FD1C7), // turquesa
  Color(0xFF8FA6D6), // pizarra
  Color(0xFFDE9A62), // canela
];

/// Paleta anterior -> nueva (misma posición). Los hábitos ya creados guardan
/// el color viejo en la BD; se traduce al pintar, sin tocar los datos.
const Map<int, Color> _legacyColors = {
  0xFF5B8DEF: Color(0xFF3D8BFF),
  0xFF7E7CE8: Color(0xFF8274FF),
  0xFFB57EDC: Color(0xFFBE68FF),
  0xFFEC6F9E: Color(0xFFFF5CA8),
  0xFFEF6C57: Color(0xFFFF6257),
  0xFFFF9F43: Color(0xFFFF8A2B),
  0xFFF2B33D: Color(0xFFFFC22E),
  0xFF9CCC65: Color(0xFFA3E635),
  0xFF4CAF7A: Color(0xFF2FD37A),
  0xFF3FB4B0: Color(0xFF1FD1C7),
  0xFF8D99AE: Color(0xFF8FA6D6),
  0xFFB08968: Color(0xFFDE9A62),
};

/// Color para pintar un hábito a partir del valor guardado.
Color habitColorFor(int argb) => _legacyColors[argb] ?? Color(argb);

IconData momentIcon(HabitMoment m) => switch (m) {
  HabitMoment.morning => Icons.wb_twilight_rounded,
  HabitMoment.afternoon => Icons.wb_sunny_rounded,
  HabitMoment.evening => Icons.nightlight_round,
  HabitMoment.anyTime => Icons.schedule_rounded,
};

String momentLabel(AppLocalizations l, HabitMoment m) => switch (m) {
  HabitMoment.morning => l.habitMomentMorning,
  HabitMoment.afternoon => l.habitMomentAfternoon,
  HabitMoment.evening => l.habitMomentEvening,
  HabitMoment.anyTime => l.habitMomentAnyTime,
};
