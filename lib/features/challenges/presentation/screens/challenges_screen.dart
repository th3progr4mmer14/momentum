import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/router/app_routes.dart';
import '../../../../l10n/l10n_x.dart';
import '../../../../shared/widgets/content_width.dart';
import '../../../../shared/widgets/empty_state.dart';
import '../../../../shared/widgets/page_header.dart';
import '../../../../shared/widgets/soon_art.dart';
import '../../../habits/presentation/habit_style.dart';
import '../../../habits/presentation/providers/habit_stats_providers.dart';
import '../../../habits/presentation/providers/habits_controller.dart';
import '../providers/challenge_providers.dart';
import '../widgets/challenge_cards.dart';
import '../widgets/medal_grid.dart';
import '../widgets/new_challenge_sheet.dart';

/// Pestaña Retos: racha, retos en curso, sugerencias, medallas e historial.
class ChallengesScreen extends ConsumerWidget {
  const ChallengesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final sources = [
      ref.watch(activeHabitsProvider),
      ref.watch(habitLogsProvider),
      ref.watch(challengesProvider),
      ref.watch(achievementsProvider),
    ];
    final bottom = MediaQuery.paddingOf(context).bottom;
    final hasHabits =
        ref.watch(activeHabitsProvider).value?.isNotEmpty ?? false;
    final hasMedals = ref.watch(unlockedMedalsProvider).isNotEmpty;

    final Widget body;
    if (sources.any((v) => v.hasError)) {
      body = EmptyState(icon: Icons.error_outline, title: l.errorGeneric);
    } else if (sources.any((v) => !v.hasValue)) {
      body = const Center(child: CircularProgressIndicator());
    } else if (!hasHabits && !hasMedals) {
      body = Padding(
        padding: EdgeInsets.only(bottom: bottom),
        child: EmptyState(
          icon: Icons.emoji_events_rounded,
          illustration: const SoonArt.rings(colors: habitColors),
          title: l.habitsEmpty,
          subtitle: l.challengesEmptyHint,
          action: FilledButton.icon(
            onPressed: () => context.push(AppRoutes.habitNew),
            icon: const Icon(Icons.add_rounded),
            label: Text(l.habitCreateFirst),
          ),
        ),
      );
    } else {
      body = _ChallengesList(bottom: bottom, hasHabits: hasHabits);
    }

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: ContentWidth(
          maxWidth: 760,
          child: Column(
            children: [
              PageHeader(title: l.navChallenges),
              Expanded(child: body),
            ],
          ),
        ),
      ),
    );
  }
}

class _ChallengesList extends ConsumerWidget {
  final double bottom;
  final bool hasHabits;

  const _ChallengesList({required this.bottom, required this.hasHabits});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final theme = Theme.of(context);
    final failed = ref.watch(failedNoticesProvider);
    final active = ref.watch(activeChallengesProvider);
    final suggestions = hasHabits
        ? ref.watch(challengeSuggestionsProvider)
        : const [];
    final history = ref.watch(challengeHistoryProvider);

    Widget heading(String text) => Padding(
      padding: const EdgeInsets.fromLTRB(4, 28, 4, 12),
      child: Semantics(
        header: true,
        child: Text(text, style: theme.textTheme.titleLarge),
      ),
    );

    return ListView(
      padding: EdgeInsets.fromLTRB(16, 4, 16, bottom + 24),
      children: [
        const StreakHero(),
        for (final v in failed)
          Padding(
            key: ValueKey('failed-${v.challenge.id}'),
            padding: const EdgeInsets.only(top: 12),
            child: FailedChallengeNotice(view: v),
          ),
        if (hasHabits) ...[
          heading(l.challengesActive),
          if (active.isEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 0, 4, 14),
              child: Text(
                l.challengesNone,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ),
          for (final v in active)
            Padding(
              key: ValueKey('active-${v.challenge.id}'),
              padding: const EdgeInsets.only(bottom: 12),
              child: ActiveChallengeCard(view: v),
            ),
          FilledButton.icon(
            onPressed: () => showNewChallengeSheet(context),
            icon: const Icon(Icons.flag_rounded),
            label: Text(l.challengeStartNew),
          ),
        ],
        if (suggestions.isNotEmpty) ...[
          heading(l.challengesSuggested),
          SuggestionsCard(suggestions: [...suggestions]),
        ],
        heading(l.medals),
        MedalGrid(
          unlocked: ref.watch(unlockedMedalsProvider),
          next: ref.watch(nextMedalsProvider),
        ),
        if (history.isNotEmpty) ...[
          const SizedBox(height: 24),
          ChallengeHistory(history: history),
        ],
      ],
    );
  }
}
