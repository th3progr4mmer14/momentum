import 'package:flutter/material.dart';
import 'package:intl/intl.dart' show DateFormat;

import '../../../../core/theme/app_tokens.dart';
import '../../../../l10n/l10n_x.dart';
import '../../domain/medals.dart';
import '../challenge_text.dart';
import '../providers/challenge_providers.dart';
import 'medal_art.dart';

/// Ganadas (a color, con fecha) y las siguientes (en gris, con lo que falta).
class MedalGrid extends StatelessWidget {
  final List<UnlockedMedal> unlocked;
  final List<LockedMedal> next;

  const MedalGrid({super.key, required this.unlocked, required this.next});

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final locale = Localizations.localeOf(context).toString();
    String date(UnlockedMedal m) =>
        DateFormat.yMMMd(locale).format(m.achievement.unlockedAt);

    return LayoutBuilder(
      builder: (context, box) {
        final scale = MediaQuery.textScalerOf(context).scale(10) / 10;
        final columns = (box.maxWidth / (104 * scale.clamp(1.0, 1.6)))
            .floor()
            .clamp(2, 6);
        final width = (box.maxWidth - 8 * (columns - 1)) / columns;
        return Wrap(
          spacing: 8,
          runSpacing: 14,
          children: [
            for (final m in unlocked)
              _MedalTile(
                key: ValueKey(m.achievement.key),
                width: width,
                medal: m.medal,
                title: medalTitle(l, m.medal),
                caption: date(m),
                description: medalEarned(l, m.medal, m.achievement.habitName),
              ),
            for (final m in next)
              _MedalTile(
                key: ValueKey('next-${m.medal.key}'),
                width: width,
                medal: m.medal,
                locked: true,
                title: medalTitle(l, m.medal),
                caption: medalLeft(l, m) ?? l.medalLocked,
                description: medalGoal(l, m.medal),
              ),
          ],
        );
      },
    );
  }
}

class _MedalTile extends StatelessWidget {
  final double width;
  final Medal medal;
  final bool locked;
  final String title;
  final String caption;
  final String description;

  const _MedalTile({
    super.key,
    required this.width,
    required this.medal,
    this.locked = false,
    required this.title,
    required this.caption,
    required this.description,
  });

  void _open(BuildContext context) {
    final theme = Theme.of(context);
    showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (context) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(28, 8, 28, 28),
          child: SizedBox(
            width: double.infinity,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                MedalArt(medal: medal, size: 176, locked: locked),
                const SizedBox(height: 20),
                Text(
                  title,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.headlineSmall,
                ),
                const SizedBox(height: 6),
                Text(
                  description,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodyLarge,
                ),
                const SizedBox(height: 6),
                Text(
                  locked ? caption : context.l10n.medalUnlockedOn(caption),
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    return SizedBox(
      width: width,
      child: Semantics(
        button: true,
        child: InkWell(
          borderRadius: AppRadii.tileAll,
          onTap: () => _open(context),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 6),
            child: Column(
              children: [
                MedalArt(medal: medal, locked: locked),
                const SizedBox(height: 8),
                Text(
                  title,
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.labelLarge?.copyWith(
                    height: 1.15,
                    color: locked ? muted : null,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  caption,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodySmall?.copyWith(color: muted),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
