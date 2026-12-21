import 'package:flutter/material.dart';

import '../../../../core/database/app_database.dart';
import '../../../../l10n/l10n_x.dart';
import '../../data/tables.dart';
import '../../../../shared/widgets/app_text_field.dart';
import '../../../../shared/widgets/primary_button.dart';
import 'habit_card.dart';

/// Bottom sheet para restar o poner el valor exacto de HOY
/// (count: unidades, duration: minutos). Regresa el nuevo valor o null.
Future<int?> showHabitAdjustSheet(
  BuildContext context, {
  required Habit habit,
  required int todayValue,
}) {
  return showModalBottomSheet<int>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => _HabitAdjustSheet(habit: habit, todayValue: todayValue),
  );
}

class _HabitAdjustSheet extends StatefulWidget {
  final Habit habit;
  final int todayValue;

  const _HabitAdjustSheet({required this.habit, required this.todayValue});

  @override
  State<_HabitAdjustSheet> createState() => _HabitAdjustSheetState();
}

class _HabitAdjustSheetState extends State<_HabitAdjustSheet> {
  late final TextEditingController _value = TextEditingController(
    text: '${widget.todayValue}',
  );

  bool get _isDuration => widget.habit.type == HabitType.duration;
  int get _step => _isDuration ? habitDurationStep : 1;
  int get _current => int.tryParse(_value.text.trim()) ?? 0;

  @override
  void dispose() {
    _value.dispose();
    super.dispose();
  }

  void _shift(int delta) {
    final next = (_current + delta).clamp(0, 1 << 31);
    setState(() => _value.text = '$next');
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final theme = Theme.of(context);
    final color = Color(widget.habit.color);
    final stepLabel = _isDuration ? '$_step min' : '$_step';

    return Padding(
      padding: EdgeInsets.fromLTRB(
        24,
        0,
        24,
        24 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(widget.habit.name, style: theme.textTheme.titleLarge),
          Text(
            l.habitAdjustTitle,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.outline,
            ),
          ),
          const SizedBox(height: 20),
          Row(
            children: [
              IconButton.outlined(
                tooltip: '${l.habitSubtract} $stepLabel',
                onPressed: () => _shift(-_step),
                icon: const Icon(Icons.remove),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: AppTextField(
                  controller: _value,
                  label: _isDuration ? l.habitExactMinutes : l.habitExactValue,
                  keyboardType: TextInputType.number,
                ),
              ),
              const SizedBox(width: 12),
              IconButton.outlined(
                tooltip: '+$stepLabel',
                onPressed: () => _shift(_step),
                icon: Icon(Icons.add, color: color),
              ),
            ],
          ),
          const SizedBox(height: 20),
          PrimaryButton(
            label: l.save,
            onPressed: () =>
                Navigator.of(context).pop(_current < 0 ? 0 : _current),
          ),
        ],
      ),
    );
  }
}
