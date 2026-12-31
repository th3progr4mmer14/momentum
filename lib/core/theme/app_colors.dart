import 'package:flutter/material.dart';

/// Paleta de Momentum. El color lo ponen los hábitos: la interfaz es tinta
/// neutra con un solo acento ("chispa") para racha, día elegido y acción
/// principal.
class AppColors {
  AppColors._();

  static const Color ink = Color(0xFF0D0C14);
  static const Color spark = Color(0xFFFFD23F);

  /// Chispa para fondo claro: anillos, iconos y foco (3:1). No para texto.
  static const Color sparkDeep = Color(0xFFD97300);

  // ---- Oscuro ----
  static const Color darkSurface = Color(0xFF181622);
  static const Color darkRaised = Color(0xFF242133);
  static const Color darkHighest = Color(0xFF302C43);
  static const Color darkText = Color(0xFFF6F3FF);
  static const Color darkMuted = Color(0xFFA8A2C0);
  static const Color darkLine = Color(0xFF37324B);

  // ---- Claro ----
  static const Color lightBackground = Color(0xFFF5F3FB);
  static const Color lightSurface = Color(0xFFFFFFFF);
  static const Color lightRaised = Color(0xFFEAE6F5);
  static const Color lightHighest = Color(0xFFDED9EE);
  static const Color lightText = Color(0xFF1B1728);
  static const Color lightMuted = Color(0xFF645D7B);
  static const Color lightLine = Color(0xFFD5CFE6);
  static const Color lightPrimary = Color(0xFF2B2244);

  static const Color success = Color(0xFF2FD37A);
  static const Color error = Color(0xFFD92D3A);
  static const Color errorDark = Color(0xFFFF7A7F);
}

/// Contraste WCAG entre dos colores opacos (1 – 21).
double contrastRatio(Color a, Color b) {
  final la = a.computeLuminance();
  final lb = b.computeLuminance();
  return la > lb ? (la + 0.05) / (lb + 0.05) : (lb + 0.05) / (la + 0.05);
}

/// Mezcla de [ink] sobre [background] con al menos 3:1 de contraste (mínimo
/// WCAG para gráficos). Cuánta tinta lleva depende de la luminancia del fondo.
Color visibleOn(Color background, Color ink) {
  var c = background;
  for (var t = 0.2; t <= 1; t += 0.05) {
    c = Color.lerp(background, ink, t)!;
    if (contrastRatio(c, background) >= 3) break;
  }
  return c;
}

/// [color] oscurecido o aclarado lo justo para leerse como texto (4.5:1)
/// sobre [background].
Color readableOn(Color color, Color background) {
  final darken = background.computeLuminance() > 0.4;
  final target = darken ? Colors.black : Colors.white;
  var c = color;
  for (var t = 0.0; t < 1; t += 0.05) {
    c = Color.lerp(color, target, t)!;
    if (contrastRatio(c, background) >= 4.5) break;
  }
  return c;
}
