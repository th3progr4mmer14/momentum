import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../l10n/l10n_x.dart';
import '../../../../shared/widgets/app_text_field.dart';
import '../../../reminders/presentation/reminder_permission.dart';
import '../../domain/reminder_times.dart';

/// "08:00" o "8:00 a.m." según el formato de hora del teléfono.
String formatReminderTime(BuildContext context, ReminderTime t) =>
    MaterialLocalizations.of(context).formatTimeOfDay(
      TimeOfDay(hour: t.hour, minute: t.minute),
      alwaysUse24HourFormat: MediaQuery.alwaysUse24HourFormatOf(context),
    );

/// Switch "Recordatorio" + horas (agregar, cambiar, quitar; máximo 5) +
/// mensaje propio opcional.
class HabitReminderField extends ConsumerWidget {
  final bool enabled;
  final List<ReminderTime> times;
  final TextEditingController messageController;
  final void Function(bool enabled, List<ReminderTime> times) onChanged;

  static const _defaultTime = ReminderTime(20, 0);

  const HabitReminderField({
    super.key,
    required this.enabled,
    required this.times,
    required this.messageController,
    required this.onChanged,
  });

  Future<ReminderTime?> _pick(
    BuildContext context,
    ReminderTime initial,
  ) async {
    final t = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: initial.hour, minute: initial.minute),
    );
    return t == null ? null : ReminderTime(t.hour, t.minute);
  }

  Future<void> _toggle(BuildContext context, WidgetRef ref, bool on) async {
    if (!on) {
      onChanged(false, times);
      return;
    }
    var list = times;
    if (list.isEmpty) {
      final t = await _pick(context, _defaultTime);
      if (t == null || !context.mounted) return;
      list = [t];
    }
    onChanged(true, list);
    // Primera vez que se activa un recordatorio: aquí se pide el permiso.
    await ensureReminderPermission(context, ref);
  }

  Future<void> _add(BuildContext context) async {
    final initial = times.isEmpty
        ? _defaultTime
        : ReminderTime((times.last.hour + 1) % 24, times.last.minute);
    final t = await _pick(context, initial);
    if (t == null) return;
    onChanged(true, normalizeReminderTimes([...times, t]));
  }

  Future<void> _edit(BuildContext context, ReminderTime old) async {
    final t = await _pick(context, old);
    if (t == null) return;
    onChanged(
      true,
      normalizeReminderTimes([
        for (final x in times)
          if (x != old) x,
        t,
      ]),
    );
  }

  void _remove(ReminderTime t) {
    final rest = [
      for (final x in times)
        if (x != t) x,
    ];
    onChanged(rest.isNotEmpty, rest);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final theme = Theme.of(context);
    final canAdd = times.length < maxReminderTimes;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          secondary: const Icon(Icons.notifications_outlined),
          title: Text(l.habitReminder),
          subtitle: Text(l.habitReminderDesc),
          value: enabled,
          onChanged: (on) => _toggle(context, ref, on),
        ),
        if (enabled) ...[
          Wrap(
            spacing: 8,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              for (final t in times)
                InputChip(
                  avatar: const Icon(Icons.schedule, size: 18),
                  label: Text(formatReminderTime(context, t)),
                  onPressed: () => _edit(context, t),
                  onDeleted: () => _remove(t),
                  deleteButtonTooltipMessage: l.delete,
                ),
              if (canAdd)
                ActionChip(
                  avatar: const Icon(Icons.add, size: 18),
                  label: Text(l.habitReminderAddTime),
                  onPressed: () => _add(context),
                )
              else
                Text(
                  l.habitReminderMax(maxReminderTimes),
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.outline,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 16),
          AppTextField(
            controller: messageController,
            label: l.habitReminderMessage,
            hint: l.habitReminderMessageHint,
            icon: Icons.chat_bubble_outline,
            maxLength: maxReminderMessageLength,
          ),
        ],
      ],
    );
  }
}
