import 'package:flutter/material.dart';

/// Limita el ancho del contenido en pantallas grandes (tablet / web / desktop).
class ContentWidth extends StatelessWidget {
  final Widget child;
  final double maxWidth;

  /// 1 = usa solo el alto del contenido (barras inferiores).
  final double? heightFactor;

  const ContentWidth({
    super.key,
    required this.child,
    this.maxWidth = 640,
    this.heightFactor,
  });

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.topCenter,
      heightFactor: heightFactor,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxWidth),
        child: child,
      ),
    );
  }
}
