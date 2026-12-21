import 'package:flutter/material.dart';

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

/// Icono de una key; si la key ya no existe cae en el icono por defecto.
IconData habitIconFor(String key) =>
    habitIcons[key] ?? habitIcons[defaultHabitIcon]!;

/// Paleta de 12 colores de tono medio: se leen bien sobre fondo claro y
/// oscuro, tanto sólidos (anillo de progreso) como con alpha (fondo del icono).
const List<Color> habitColors = [
  Color(0xFF5B8DEF), // azul
  Color(0xFF7E7CE8), // índigo
  Color(0xFFB57EDC), // morado
  Color(0xFFEC6F9E), // rosa
  Color(0xFFEF6C57), // coral
  Color(0xFFFF9F43), // naranja
  Color(0xFFF2B33D), // ámbar
  Color(0xFF9CCC65), // lima
  Color(0xFF4CAF7A), // verde
  Color(0xFF3FB4B0), // turquesa
  Color(0xFF8D99AE), // pizarra
  Color(0xFFB08968), // café
];
