import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../l10n/l10n_x.dart';
import '../../../../shared/widgets/content_width.dart';
import '../../../../shared/widgets/pill_selector.dart';
import '../../../../shared/widgets/section_card.dart';
import '../providers/settings_controller.dart';

class MonitoringScreen extends ConsumerWidget {
  const MonitoringScreen({super.key});

  static const _options = [2, 5, 10, 30];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final settings = ref.watch(settingsControllerProvider);
    final ctrl = ref.read(settingsControllerProvider.notifier);

    return Scaffold(
      appBar: AppBar(title: Text(l.settingsMonitoring)),
      body: ContentWidth(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            SectionCard(
              title: l.refreshInterval,
              children: [
                Text(l.refreshEvery(settings.refreshSeconds)),
                const SizedBox(height: 12),
                PillSelector<int>(
                  options: [for (final s in _options) PillOption(s, '$s s')],
                  selected: settings.refreshSeconds,
                  onChanged: ctrl.setRefreshSeconds,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
