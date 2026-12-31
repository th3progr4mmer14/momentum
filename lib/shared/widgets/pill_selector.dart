import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_tokens.dart';

class PillOption<T> {
  final T value;
  final String label;
  final IconData? icon;

  /// Color propio: tiñe el icono y, elegida, la píldora completa.
  final Color? color;

  const PillOption(this.value, this.label, [this.icon, this.color]);
}

/// Elegir una opción entre pocas. A diferencia de SegmentedButton, pasa a
/// otra línea cuando no cabe (idiomas largos, letra grande).
class PillSelector<T> extends StatelessWidget {
  final List<PillOption<T>> options;
  final T selected;
  final ValueChanged<T> onChanged;

  /// Cuadrícula de N columnas del mismo ancho. null = ancho natural.
  final int? columns;

  /// Una sola fila deslizable, con este margen a los lados.
  final EdgeInsets? _scrollPadding;

  const PillSelector({
    super.key,
    required this.options,
    required this.selected,
    required this.onChanged,
    this.columns,
  }) : _scrollPadding = null;

  const PillSelector.scroll({
    super.key,
    required this.options,
    required this.selected,
    required this.onChanged,
    EdgeInsets padding = EdgeInsets.zero,
  }) : columns = null,
       _scrollPadding = padding;

  Widget _pill(PillOption<T> o) => _Pill(
    option: o,
    selected: o.value == selected,
    fill: columns != null,
    onTap: () => onChanged(o.value),
  );

  @override
  Widget build(BuildContext context) {
    if (_scrollPadding != null) {
      return SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: _scrollPadding,
        child: Row(
          children: [
            for (final (i, o) in options.indexed) ...[
              if (i > 0) const SizedBox(width: 8),
              _pill(o),
            ],
          ],
        ),
      );
    }
    final columns = this.columns;
    if (columns == null) {
      return Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [for (final o in options) _pill(o)],
      );
    }
    return Column(
      children: [
        for (var row = 0; row < options.length; row += columns) ...[
          if (row > 0) const SizedBox(height: 8),
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (var i = row; i < row + columns; i++) ...[
                  if (i > row) const SizedBox(width: 8),
                  Expanded(
                    child: i < options.length
                        ? _pill(options[i])
                        : const SizedBox.shrink(),
                  ),
                ],
              ],
            ),
          ),
        ],
      ],
    );
  }
}

class _Pill extends StatelessWidget {
  final PillOption<Object?> option;
  final bool selected;
  final VoidCallback onTap;

  /// Ocupa todo el ancho disponible, con el contenido centrado.
  final bool fill;

  const _Pill({
    required this.option,
    required this.selected,
    required this.onTap,
    required this.fill,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final own = option.color;
    final fg = !selected
        ? scheme.onSurface
        : (own == null ? scheme.onPrimary : AppColors.ink);
    return Semantics(
      button: true,
      selected: selected,
      inMutuallyExclusiveGroup: true,
      child: AnimatedContainer(
        duration: AppMotion.of(context, AppMotion.fast),
        curve: AppMotion.curve,
        decoration: ShapeDecoration(
          color: selected ? own ?? scheme.primary : scheme.surfaceContainerHigh,
          shape: const StadiumBorder(),
        ),
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            customBorder: const StadiumBorder(),
            onTap: onTap,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 48),
              child: Padding(
                padding: EdgeInsets.symmetric(horizontal: fill ? 8 : 16),
                child: Row(
                  mainAxisSize: fill ? MainAxisSize.max : MainAxisSize.min,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    if (option.icon != null) ...[
                      Icon(
                        option.icon,
                        size: 20,
                        color: selected || own == null
                            ? fg
                            : visibleOn(scheme.surfaceContainerHigh, own),
                      ),
                      const SizedBox(width: 8),
                    ],
                    Flexible(
                      // En columnas iguales, encoge un poco antes que cortar.
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          option.label,
                          maxLines: 1,
                          style: Theme.of(
                            context,
                          ).textTheme.labelLarge?.copyWith(color: fg),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
