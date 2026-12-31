import 'package:flutter/material.dart';

import '../../core/theme/app_tokens.dart';

class PillOption<T> {
  final T value;
  final String label;
  final IconData? icon;

  const PillOption(this.value, this.label, [this.icon]);
}

/// Elegir una opción entre pocas. A diferencia de SegmentedButton, pasa a
/// otra línea cuando no cabe (idiomas largos, letra grande).
class PillSelector<T> extends StatelessWidget {
  final List<PillOption<T>> options;
  final T selected;
  final ValueChanged<T> onChanged;

  const PillSelector({
    super.key,
    required this.options,
    required this.selected,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 8,
    runSpacing: 8,
    children: [
      for (final o in options)
        _Pill(
          option: o,
          selected: o.value == selected,
          onTap: () => onChanged(o.value),
        ),
    ],
  );
}

class _Pill extends StatelessWidget {
  final PillOption<Object?> option;
  final bool selected;
  final VoidCallback onTap;

  const _Pill({
    required this.option,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final fg = selected ? scheme.onPrimary : scheme.onSurface;
    return Semantics(
      button: true,
      selected: selected,
      inMutuallyExclusiveGroup: true,
      child: AnimatedContainer(
        duration: AppMotion.of(context, AppMotion.fast),
        curve: AppMotion.curve,
        decoration: ShapeDecoration(
          color: selected ? scheme.primary : scheme.surfaceContainerHigh,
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
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (option.icon != null) ...[
                      Icon(option.icon, size: 20, color: fg),
                      const SizedBox(width: 8),
                    ],
                    Flexible(
                      child: Text(
                        option.label,
                        style: Theme.of(
                          context,
                        ).textTheme.labelLarge?.copyWith(color: fg),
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
