import 'package:flutter/material.dart';

import '../../../../core/database/app_database.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../l10n/l10n_x.dart';
import '../../../../shared/widgets/app_text_field.dart';
import '../../../../shared/widgets/primary_button.dart';
import '../../data/tables.dart';
import '../../domain/format_minutes.dart';
import '../habit_style.dart';
import 'habit_card.dart';

/// Bottom sheet para restar o poner el valor exacto del día seleccionado.
/// count: unidades. duration: horas + minutos (regresa minutos).
/// Regresa el nuevo valor o null.
Future<int?> showHabitAdjustSheet(
  BuildContext context, {
  required Habit habit,
  required int dayValue,
  required String title,
}) {
  return showModalBottomSheet<int>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    // Encima de la barra flotante.
    useRootNavigator: true,
    builder: (_) =>
        _HabitAdjustSheet(habit: habit, dayValue: dayValue, title: title),
  );
}

class _HabitAdjustSheet extends StatefulWidget {
  final Habit habit;
  final int dayValue;
  final String title;

  const _HabitAdjustSheet({
    required this.habit,
    required this.dayValue,
    required this.title,
  });

  @override
  State<_HabitAdjustSheet> createState() => _HabitAdjustSheetState();
}

class _HabitAdjustSheetState extends State<_HabitAdjustSheet> {
  // count: _main = unidades. duration: _main = horas, _minutes = minutos.
  late final TextEditingController _main;
  late final TextEditingController _minutes;

  bool get _isDuration => widget.habit.type == HabitType.duration;
  int get _step => _isDuration ? habitDurationStep : 1;

  static int _parse(TextEditingController c) {
    final n = int.tryParse(c.text.trim()) ?? 0;
    return n < 0 ? 0 : n;
  }

  /// Valor actual del formulario (en minutos si es duration).
  int get _current =>
      _isDuration ? _parse(_main) * 60 + _parse(_minutes) : _parse(_main);

  @override
  void initState() {
    super.initState();
    final v = widget.dayValue;
    _main = TextEditingController(text: _isDuration ? '${v ~/ 60}' : '$v');
    _minutes = TextEditingController(text: '${v % 60}');
    // Para refrescar el texto formateado mientras escribes.
    _main.addListener(_refresh);
    _minutes.addListener(_refresh);
  }

  void _refresh() => setState(() {});

  @override
  void dispose() {
    _main.dispose();
    _minutes.dispose();
    super.dispose();
  }

  void _shift(int delta) {
    final next = (_current + delta).clamp(0, 1 << 31);
    if (_isDuration) {
      _main.text = '${next ~/ 60}';
      _minutes.text = '${next % 60}';
    } else {
      _main.text = '$next';
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final theme = Theme.of(context);
    final color = readableOn(
      habitColorFor(widget.habit.color),
      theme.colorScheme.surfaceContainerLow,
    );
    final stepLabel = _isDuration ? formatMinutes(_step) : '$_step';

    final input = _isDuration
        ? Row(
            children: [
              Expanded(
                child: AppTextField(
                  controller: _main,
                  label: l.habitHours,
                  keyboardType: TextInputType.number,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: AppTextField(
                  controller: _minutes,
                  label: l.habitMinutes,
                  keyboardType: TextInputType.number,
                ),
              ),
            ],
          )
        : AppTextField(
            controller: _main,
            label: l.habitExactValue,
            keyboardType: TextInputType.number,
          );

    return Padding(
      padding: EdgeInsets.fromLTRB(
        24,
        0,
        24,
        24 +
            MediaQuery.viewInsetsOf(context).bottom +
            MediaQuery.paddingOf(context).bottom,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(widget.habit.name, style: theme.textTheme.titleLarge),
          Text(
            widget.title,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.outline,
            ),
          ),
          if (_isDuration) ...[
            const SizedBox(height: 12),
            Text(
              l.habitProgressText(
                formatMinutes(_current),
                formatMinutes(widget.habit.target),
              ),
              style: theme.textTheme.headlineSmall?.copyWith(color: color),
            ),
          ],
          const SizedBox(height: 20),
          Row(
            children: [
              IconButton.filledTonal(
                tooltip: '${l.habitSubtract} $stepLabel',
                onPressed: () => _shift(-_step),
                icon: const Icon(Icons.remove),
              ),
              const SizedBox(width: 12),
              Expanded(child: input),
              const SizedBox(width: 12),
              IconButton.filledTonal(
                tooltip: '+$stepLabel',
                onPressed: () => _shift(_step),
                icon: Icon(Icons.add, color: color),
              ),
            ],
          ),
          const SizedBox(height: 20),
          PrimaryButton(
            label: l.save,
            onPressed: () => Navigator.of(context).pop(_current),
          ),
        ],
      ),
    );
  }
}
