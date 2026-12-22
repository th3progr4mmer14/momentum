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
import '../../domain/habit_progress.dart';
import '../../domain/reminder_times.dart';
import '../habit_style.dart';
import '../providers/habit_stats_providers.dart';
import '../providers/habits_controller.dart';
import '../widgets/habit_card.dart';
import '../widgets/habit_reminder_field.dart';
import '../widgets/habit_stats_section.dart';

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
  // Meta de count y de check semanal (días por semana).
  late final TextEditingController _target;
  late final TextEditingController _unit;
  // Meta de duration: se captura en horas + minutos y se guarda en minutos.
  late final TextEditingController _hours;
  late final TextEditingController _minutes;
  Habit? _existing;
  late String _icon;
  late int _color;
  late HabitType _type;
  late HabitPeriod _period;
  late bool _reminderEnabled;
  late List<ReminderTime> _reminderTimes;
  late final TextEditingController _reminderMessage;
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
    final isDuration = e?.type == HabitType.duration;
    final usesTarget =
        e != null &&
        (e.type == HabitType.count ||
            (e.type == HabitType.check && e.period == HabitPeriod.weekly));
    _target = TextEditingController(text: usesTarget ? '${e.target}' : '');
    // La unidad solo aplica a count; en duration se ignora la que haya.
    _unit = TextEditingController(
      text: e?.type == HabitType.count ? (e?.unit ?? '') : '',
    );
    _hours = TextEditingController(
      text: isDuration ? '${e!.target ~/ 60}' : '',
    );
    _minutes = TextEditingController(
      text: isDuration ? '${e!.target % 60}' : '',
    );
    _icon = habitIcons.containsKey(e?.icon) ? e!.icon : defaultHabitIcon;
    _color = e?.color ?? habitColors.first.toARGB32();
    _type = e?.type ?? HabitType.check;
    _period = e?.period ?? HabitPeriod.daily;
    _reminderTimes = e == null ? [] : decodeReminderTimes(e.reminderTimes);
    _reminderEnabled =
        (e?.reminderEnabled ?? false) && _reminderTimes.isNotEmpty;
    _reminderMessage = TextEditingController(text: e?.reminderMessage ?? '');

    // La vista previa se actualiza mientras escribes.
    for (final c in [_name, _target, _unit, _hours, _minutes]) {
      c.addListener(_refresh);
    }
  }

  void _refresh() => setState(() {});

  @override
  void dispose() {
    _name.dispose();
    _target.dispose();
    _unit.dispose();
    _hours.dispose();
    _minutes.dispose();
    _reminderMessage.dispose();
    super.dispose();
  }

  static int? _parseOrZero(String text) {
    final t = text.trim();
    if (t.isEmpty) return 0;
    return int.tryParse(t);
  }

  /// Minutos de la meta de duration (null si algún campo es inválido).
  int? get _durationMinutes {
    final h = _parseOrZero(_hours.text);
    final m = _parseOrZero(_minutes.text);
    if (h == null || m == null) return null;
    return h * 60 + m;
  }

  /// Encendido y con al menos una hora (sin horas no hay qué recordar).
  bool get _reminderOn => _reminderEnabled && _reminderTimes.isNotEmpty;

  bool get _isWeeklyCheck =>
      _type == HabitType.check && _period == HabitPeriod.weekly;

  int get _targetValue {
    final raw = switch (_type) {
      HabitType.check when !_isWeeklyCheck => 1,
      HabitType.duration => _durationMinutes ?? 1,
      _ => int.tryParse(_target.text.trim()) ?? 1,
    };
    return effectiveTarget(_type, _period, raw);
  }

  /// Solo count tiene unidad libre; duration siempre es en minutos.
  String? get _unitValue {
    if (_type != HabitType.count) return null;
    final u = _unit.text.trim();
    return u.isEmpty ? null : u;
  }

  String? _validateDaysPerWeek(String? v) {
    final n = int.tryParse(v?.trim() ?? '');
    if (n == null || n < 1 || n > maxDaysPerWeek) {
      return context.l10n.habitDaysPerWeekInvalid(maxDaysPerWeek);
    }
    return null;
  }

  String? _validateHours(String? v) {
    final l = context.l10n;
    final h = _parseOrZero(v ?? '');
    if (h == null || h < 0) return l.invalidNumber;
    // El total > 0 se reporta aquí (un solo mensaje para los dos campos).
    final total = _durationMinutes;
    if (total != null && total <= 0) return l.habitDurationRequired;
    return null;
  }

  String? _validateMinutes(String? v) {
    final m = _parseOrZero(v ?? '');
    if (m == null || m < 0 || m > 59) return context.l10n.invalidNumber;
    return null;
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
      reminderEnabled: _reminderOn,
      reminderTimes: encodeReminderTimes(_reminderTimes),
      reminderMessage: normalizeReminderMessage(_reminderMessage.text),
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
        reminderEnabled: _reminderOn,
        reminderTimes: _reminderTimes,
        reminderMessage: _reminderMessage.text,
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
          reminderEnabled: _reminderOn,
          reminderTimes: encodeReminderTimes(_reminderTimes),
          reminderMessage: Value(
            normalizeReminderMessage(_reminderMessage.text),
          ),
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

  /// Meta según tipo y periodo. Va después del periodo porque el check
  /// solo pide meta si es semanal.
  List<Widget> _goalFields(AppLocalizations l, TextStyle? sectionStyle) {
    switch (_type) {
      case HabitType.check:
        if (!_isWeeklyCheck) return const [];
        return [
          const SizedBox(height: 24),
          AppTextField(
            controller: _target,
            label: l.habitDaysPerWeek,
            icon: Icons.event_repeat,
            keyboardType: TextInputType.number,
            validator: _validateDaysPerWeek,
          ),
        ];
      case HabitType.count:
        return [
          const SizedBox(height: 24),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: AppTextField(
                  controller: _target,
                  label: l.habitTarget,
                  icon: Icons.flag_outlined,
                  keyboardType: TextInputType.number,
                  validator: Validators.positiveInteger(context),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: AppTextField(controller: _unit, label: l.habitUnit),
              ),
            ],
          ),
        ];
      case HabitType.duration:
        return [
          const SizedBox(height: 24),
          Text(l.habitDurationTarget, style: sectionStyle),
          const SizedBox(height: 8),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: AppTextField(
                  controller: _hours,
                  label: l.habitHours,
                  icon: Icons.timer_outlined,
                  keyboardType: TextInputType.number,
                  validator: _validateHours,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: AppTextField(
                  controller: _minutes,
                  label: l.habitMinutes,
                  keyboardType: TextInputType.number,
                  validator: _validateMinutes,
                ),
              ),
            ],
          ),
        ];
    }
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
    final id = _existing?.id;
    final streak = id == null
        ? 0
        : ref.watch(habitStreaksProvider.select((m) => m[id]?.current ?? 0));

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
                if (_existing != null) ...[
                  HabitStatsSection(habitId: _existing!.id),
                  const SizedBox(height: 24),
                ],
                Text(l.habitPreview, style: sectionStyle),
                const SizedBox(height: 8),
                // Solo visual: los botones no hacen nada aquí.
                IgnorePointer(
                  child: HabitCard(
                    habit: draft,
                    progress: preview,
                    streak: streak,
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
                  onSelectionChanged: (s) => setState(() => _type = s.first),
                ),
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
                ..._goalFields(l, sectionStyle),
                const SizedBox(height: 24),
                HabitReminderField(
                  enabled: _reminderEnabled,
                  times: _reminderTimes,
                  messageController: _reminderMessage,
                  onChanged: (enabled, times) => setState(() {
                    _reminderEnabled = enabled;
                    _reminderTimes = times;
                  }),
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
