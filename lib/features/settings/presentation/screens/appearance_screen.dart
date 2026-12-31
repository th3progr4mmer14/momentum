import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../l10n/l10n_x.dart';
import '../../../../shared/widgets/content_width.dart';
import '../../../../shared/widgets/pill_selector.dart';
import '../../../../shared/widgets/section_card.dart';
import '../providers/settings_controller.dart';

class AppearanceScreen extends ConsumerWidget {
  const AppearanceScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final settings = ref.watch(settingsControllerProvider);
    final ctrl = ref.read(settingsControllerProvider.notifier);

    return Scaffold(
      appBar: AppBar(title: Text(l.settingsAppearance)),
      body: ContentWidth(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            SectionCard(
              title: l.theme,
              children: [
                PillSelector<ThemeMode>(
                  options: [
                    PillOption(
                      ThemeMode.dark,
                      l.themeDark,
                      Icons.dark_mode_rounded,
                    ),
                    PillOption(
                      ThemeMode.light,
                      l.themeLight,
                      Icons.light_mode_rounded,
                    ),
                    PillOption(
                      ThemeMode.system,
                      l.systemDefault,
                      Icons.brightness_auto_rounded,
                    ),
                  ],
                  selected: settings.themeMode,
                  onChanged: ctrl.setThemeMode,
                ),
              ],
            ),
            const SizedBox(height: 12),
            SectionCard(
              title: l.language,
              children: [
                PillSelector<String>(
                  options: [
                    PillOption('system', l.systemDefault),
                    const PillOption('es', 'Español'),
                    const PillOption('en', 'English'),
                  ],
                  selected: settings.languageCode ?? 'system',
                  onChanged: (v) => ctrl.setLanguage(v == 'system' ? null : v),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
