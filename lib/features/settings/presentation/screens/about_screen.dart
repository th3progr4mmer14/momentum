import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../l10n/l10n_x.dart';
import '../../../../shared/widgets/content_width.dart';
import '../../../../shared/widgets/icon_badge.dart';

class AboutScreen extends StatelessWidget {
  const AboutScreen({super.key});

  // Cámbiala por package_info_plus si quieres leerla automáticamente.
  static const _version = '1.0.0';

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(title: Text(l.settingsAbout)),
      body: ContentWidth(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            children: [
              const SizedBox(height: 24),
              const IconBadge(
                icon: Icons.bolt_rounded,
                color: AppColors.spark,
                size: 96,
              ),
              const SizedBox(height: 16),
              Text(l.appName, style: theme.textTheme.headlineMedium),
              Text('${l.version} $_version', style: theme.textTheme.bodyMedium),
              const SizedBox(height: 24),
              OutlinedButton(
                onPressed: () => showLicensePage(
                  context: context,
                  applicationName: l.appName,
                  applicationVersion: _version,
                ),
                child: Text(l.licenses),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
