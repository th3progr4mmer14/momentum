import 'package:drift/drift.dart' show Value;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/database/app_database.dart';
import '../../../../l10n/l10n_x.dart';
import '../../../../shared/utils/validators.dart';
import '../../../../shared/widgets/app_text_field.dart';
import '../../../../shared/widgets/confirm_dialog.dart';
import '../../../../shared/widgets/content_width.dart';
import '../../../../shared/widgets/primary_button.dart';
import '../../data/tables.dart';
import '../habit_style.dart';
import '../providers/habits_controller.dart';
import '../widgets/habit_card.dart';

/// Sirve para crear (habitId == null) y para editar.
class HabitFormScreen extends ConsumerStatefulWidget {
  final int? habitId;
  const HabitFormScreen({super.key, this.habitId});

  @override
  ConsumerState<HabitFormScreen> createState() => _HabitFormScreenState();
}

class _HabitFormScreenState extends ConsumerState<HabitFormScreen> {
  static const _nameMax = 60;

  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _name;
  late final TextEditingController _target;
  late final TextEditingController _unit;
  Habit? _existing;
  late String _icon;
  late int _color;
  late HabitType _type;
  late HabitPeriod _period;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final id = widget.habitId;
    if (id != null) {
      final list = ref.read(activeHabitsProvider).value ?? <Habit>[];
      _existing = list.where((h) => h.id == id).firstOrNull;
    }
    final e = _existing;
    _name = TextEditingController(text: e?.name ?? '');
    _target = TextEditingController(text: e == null ? '' : '${e.target}');
    _unit = TextEditingController(text: e?.unit ?? '');
    _icon = habitIcons.containsKey(e?.icon) ? e!.icon : defaultHabitIcon;
    _color = e?.color ?? habitColors.first.toARGB32();
    _type = e?.type ?? HabitType.check;
    _period = e?.period ?? HabitPeriod.daily;

    // La vista previa se actualiza mientras escribes.
    for (final c in [_name, _target, _unit]) {
      c.addListener(_refresh);
    }
  }

  void _refresh() => setState(() {});

  @override
  void dispose() {
    _name.dispose();
    _target.dispose();
    _unit.dispose();
    super.dispose();
  }

  void _setType(HabitType type) {
    final minutes = context.l10n.habitMinutesUnit;
    setState(() {
      // "min" por defecto en Tiempo; se quita si cambias a otro tipo.
      if (type == HabitType.duration && _unit.text.trim().isEmpty) {
        _unit.text = minutes;
      } else if (_type == HabitType.duration &&
          type != HabitType.duration &&
          _unit.text.trim() == minutes) {
        _unit.text = '';
      }
      _type = type;
    });
  }

  int get _targetValue =>
      _type == HabitType.check ? 1 : (int.tryParse(_target.text.trim()) ?? 1);

  String? get _unitValue {
    if (_type == HabitType.check) return null;
    final u = _unit.text.trim();
    return u.isEmpty ? null : u;
  }

  Habit _draft(String fallbackName) {
    final name = _name.text.trim();
    return Habit(
      id: _existing?.id ?? -1,
      name: name.isEmpty ? fallbackName : name,
      color: _color,
      icon: _icon,
      type: _type,
      target: _targetValue,
      unit: _unitValue,
      period: _period,
      sortOrder: _existing?.sortOrder ?? 0,
      archived: false,
      createdAt: _existing?.createdAt ?? DateTime(2000),
    );
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);

    final ctrl = ref.read(habitsControllerProvider);
    final existing = _existing;
    if (existing == null) {
      final habits = ref.read(activeHabitsProvider).value ?? <Habit>[];
      final nextOrder = habits.fold<int>(
        0,
        (m, h) => h.sortOrder >= m ? h.sortOrder + 1 : m,
      );
      await ctrl.create(
        name: _name.text.trim(),
        color: _color,
        icon: _icon,
        type: _type,
        target: _targetValue,
        unit: _unitValue,
        period: _period,
        sortOrder: nextOrder,
      );
    } else {
      await ctrl.update(
        existing.copyWith(
          name: _name.text.trim(),
          color: _color,
          icon: _icon,
          type: _type,
          target: _targetValue,
          unit: Value(_unitValue),
          period: _period,
        ),
      );
    }

    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(context.l10n.saved)));
    context.pop();
  }

  Future<void> _delete() async {
    final l = context.l10n;
    final ok = await showConfirmDialog(
      context,
      title: l.habitDeleteTitle,
      message: l.habitDeleteConfirm(_existing!.name),
    );
    if (!ok) return;
    await ref.read(habitsControllerProvider).delete(_existing!.id);
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(l.deleted)));
    context.pop();
  }

  String? _validateName(String? v) {
    final l = context.l10n;
    final text = v?.trim() ?? '';
    if (text.isEmpty) return l.fieldRequired;
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final theme = Theme.of(context);
    final sectionStyle = theme.textTheme.titleSmall;

    // Progreso real (si estás editando) para la vista previa.
    final draft = _draft(l.habitPreviewName);
    final preview = progressFor(
      draft,
      ref.watch(todayValuesProvider).value ?? const {},
      ref.watch(weekValuesProvider).value ?? const {},
    );

    return Scaffold(
      appBar: AppBar(
        title: Text(_existing == null ? l.habitAdd : l.habitEdit),
        actions: [
          if (_existing != null)
            IconButton(
              tooltip: l.delete,
              icon: const Icon(Icons.delete_outline),
              onPressed: _delete,
            ),
        ],
      ),
      body: ContentWidth(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(l.habitPreview, style: sectionStyle),
                const SizedBox(height: 8),
                // Solo visual: los botones no hacen nada aquí.
                IgnorePointer(
                  child: HabitCard(
                    habit: draft,
                    progress: preview,
                    onAction: () {},
                    onActionLongPress: () {},
                  ),
                ),
                const SizedBox(height: 24),
                AppTextField(
                  controller: _name,
                  label: l.habitName,
                  icon: Icons.label_outline,
                  maxLength: _nameMax,
                  validator: _validateName,
                ),
                const SizedBox(height: 16),
                Text(l.habitIcon, style: sectionStyle),
                const SizedBox(height: 8),
                _IconPicker(
                  selected: _icon,
                  color: Color(_color),
                  onChanged: (key) => setState(() => _icon = key),
                ),
                const SizedBox(height: 16),
                Text(l.habitColor, style: sectionStyle),
                const SizedBox(height: 8),
                _ColorPicker(
                  selected: _color,
                  onChanged: (c) => setState(() => _color = c),
                ),
                const SizedBox(height: 24),
                Text(l.habitType, style: sectionStyle),
                const SizedBox(height: 8),
                SegmentedButton<HabitType>(
                  showSelectedIcon: false,
                  segments: [
                    ButtonSegment(
                      value: HabitType.check,
                      icon: const Icon(Icons.check),
                      label: Text(l.habitTypeCheck),
                    ),
                    ButtonSegment(
                      value: HabitType.count,
                      icon: const Icon(Icons.exposure_plus_1),
                      label: Text(l.habitTypeCount),
                    ),
                    ButtonSegment(
                      value: HabitType.duration,
                      icon: const Icon(Icons.timer_outlined),
                      label: Text(l.habitTypeDuration),
                    ),
                  ],
                  selected: {_type},
                  onSelectionChanged: (s) => _setType(s.first),
                ),
                if (_type != HabitType.check) ...[
                  const SizedBox(height: 16),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: AppTextField(
                          controller: _target,
                          label: _type == HabitType.duration
                              ? l.habitTargetMinutes
                              : l.habitTarget,
                          icon: Icons.flag_outlined,
                          keyboardType: TextInputType.number,
                          validator: Validators.positiveInteger(context),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: AppTextField(
                          controller: _unit,
                          label: l.habitUnit,
                        ),
                      ),
                    ],
                  ),
                ],
                const SizedBox(height: 24),
                Text(l.habitPeriod, style: sectionStyle),
                const SizedBox(height: 8),
                SegmentedButton<HabitPeriod>(
                  showSelectedIcon: false,
                  segments: [
                    ButtonSegment(
                      value: HabitPeriod.daily,
                      icon: const Icon(Icons.today_outlined),
                      label: Text(l.habitPeriodDaily),
                    ),
                    ButtonSegment(
                      value: HabitPeriod.weekly,
                      icon: const Icon(Icons.date_range_outlined),
                      label: Text(l.habitPeriodWeekly),
                    ),
                  ],
                  selected: {_period},
                  onSelectionChanged: (s) => setState(() => _period = s.first),
                ),
                const SizedBox(height: 32),
                PrimaryButton(
                  label: l.save,
                  isLoading: _saving,
                  onPressed: _submit,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _IconPicker extends StatelessWidget {
  final String selected;
  final Color color;
  final ValueChanged<String> onChanged;

  const _IconPicker({
    required this.selected,
    required this.color,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final entries = habitIcons.entries.toList();

    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: entries.length,
      gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
        maxCrossAxisExtent: 56,
        mainAxisSpacing: 8,
        crossAxisSpacing: 8,
      ),
      itemBuilder: (context, i) {
        final e = entries[i];
        final isSelected = e.key == selected;
        return Semantics(
          selected: isSelected,
          button: true,
          label: e.key,
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: () => onChanged(e.key),
            child: CircleAvatar(
              backgroundColor: isSelected
                  ? color
                  : scheme.surfaceContainerHighest,
              child: Icon(
                e.value,
                color: isSelected ? Colors.white : scheme.onSurfaceVariant,
              ),
            ),
          ),
        );
      },
    );
  }
}

class _ColorPicker extends StatelessWidget {
  final int selected;
  final ValueChanged<int> onChanged;

  const _ColorPicker({required this.selected, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (final c in habitColors)
            Padding(
              padding: const EdgeInsets.only(right: 10),
              child: InkWell(
                customBorder: const CircleBorder(),
                onTap: () => onChanged(c.toARGB32()),
                child: Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: c,
                    shape: BoxShape.circle,
                    border: c.toARGB32() == selected
                        ? Border.all(color: scheme.onSurface, width: 3)
                        : null,
                  ),
                  child: c.toARGB32() == selected
                      ? const Icon(Icons.check, color: Colors.white)
                      : null,
                ),
              ),
            ),
        ],
      ),
    );
  }
}
