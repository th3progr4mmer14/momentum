import 'package:flutter/material.dart';

/// Radios: más grande cuanto más grande es la pieza.
class AppRadii {
  AppRadii._();

  static const double control = 18;
  static const double tile = 16;
  static const double card = 24;
  static const double sheet = 28;

  static const BorderRadius controlAll = BorderRadius.all(
    Radius.circular(control),
  );
  static const BorderRadius tileAll = BorderRadius.all(Radius.circular(tile));
  static const BorderRadius cardAll = BorderRadius.all(Radius.circular(card));
}

/// Duraciones y curvas. Usa [of] para respetar "Reducir movimiento".
class AppMotion {
  AppMotion._();

  static const Duration fast = Duration(milliseconds: 180);
  static const Duration medium = Duration(milliseconds: 320);

  /// La carga de color de una card.
  static const Duration fill = Duration(milliseconds: 620);
  static const Curve curve = Curves.easeOutQuart;

  static Duration of(BuildContext context, Duration duration) =>
      MediaQuery.disableAnimationsOf(context) ? Duration.zero : duration;
}

/// Solo lo que flota sobre el contenido lleva sombra.
class AppShadows {
  AppShadows._();

  static List<BoxShadow> floating(Brightness b) => [
    BoxShadow(
      color: Colors.black.withValues(alpha: b == Brightness.dark ? 0.45 : 0.14),
      blurRadius: 28,
      offset: const Offset(0, 10),
    ),
  ];
}
