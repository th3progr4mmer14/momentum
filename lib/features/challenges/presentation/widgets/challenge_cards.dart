import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart' show DateFormat;

import '../../../../core/theme/app_colors.dart';
import '../../../../l10n/l10n_x.dart';
import '../../../../shared/widgets/confirm_dialog.dart';
import '../../../../shared/widgets/icon_badge.dart';
import '../../../../shared/widgets/section_card.dart';
import '../../../habits/data/tables.dart';
import '../../../habits/domain/day_completion.dart';
import '../../../habits/presentation/habit_style.dart';
import '../../../habits/presentation/providers/habit_day_providers.dart';
import '../../../habits/presentation/providers/habit_stats_providers.dart';
import '../../../habits/presentation/providers/habits_controller.dart';
import '../../../habits/presentation/widgets/habit_streak_badge.dart';
import '../../data/tables.dart';
import '../../domain/challenge_progress.dart';
import '../../domain/challenge_suggestions.dart';
import '../../domain/medals.dart';
import '../providers/challenge_providers.dart';
import 'medal_art.dart';
import 'milestone_bar.dart';
import 'new_challenge_sheet.dart';

Color _colorOf(ChallengeView v) =>
    v.habit == null ? AppColors.spark : habitColorFor(v.habit!.color);

Widget _badgeOf(ChallengeView v, {double size = 44}) => IconBadge(
  icon: v.isGlobal
      ? perfectDaysIcon
      : (v.habit == null ? Icons.flag_rounded : habitIconFor(v.habit!.icon)),
  color: _colorOf(v),
  size: size,
);

String _nameOf(AppLocalizations l, ChallengeView v) =>
    v.isGlobal ? l.challengePerfectDays : v.habitName ?? '';

String _lengthOf(AppLocalizations l, ChallengeView v) =>
    habitStreakText(l, v.challenge.period, v.challenge.durationDays);

/// Racha global y lo que falta para el siguiente hito.
class StreakHero extends ConsumerWidget {
  const StreakHero({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final theme = Theme.of(context);
    final streak = ref.watch(globalStreakProvider);
    final next = nextStreakMilestone(streak);
    final medal = Medal.streak(next ?? globalStreakMedals.last);
    final owned = ref
        .watch(unlockedMedalsProvider)
        .any((m) => m.medal.key == medal.key);
    final goal = l.habitStreakDays(medal.value);
    // Con hoy pendiente, la medalla se gana hoy mismo, no mañana.
    final todayDone = dayCompletion(
      ref.watch(habitStatsMapProvider).values,
      ref.watch(todayProvider),
    ).isPerfect;

    return SectionCard(
      children: [
        Row(
          children: [
            Expanded(
              child: MergeSemantics(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        '🔥 $streak',
                        style: theme.textTheme.displaySmall?.copyWith(
                          fontSize: 60,
                          height: 1.05,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      l.challengeHeroCaption(streak),
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 12),
            MedalArt(medal: medal, size: 96, locked: !owned),
          ],
        ),
        const SizedBox(height: 16),
        MilestoneBar(
          value: next == null ? 1 : streak,
          length: next ?? 1,
          milestones: next == null ? const [] : [next],
          color: theme.colorScheme.tertiary,
        ),
        Text(
          next == null
              ? l.challengeHeroMax
              : owned
              ? l.challengeHeroAgain(next - streak, goal)
              : next - streak == 1 && todayDone
              ? l.challengeHeroTomorrow(goal)
              : l.challengeHeroNext(next - streak, goal),
          style: theme.textTheme.labelLarge,
        ),
      ],
    );
  }
}

/// Reto en curso.
class ActiveChallengeCard extends ConsumerWidget {
  final ChallengeView view;

  const ActiveChallengeCard({super.key, required this.view});

  Future<void> _abandon(BuildContext context, WidgetRef ref) async {
    final l = context.l10n;
    final dao = ref.read(challengesDaoProvider);
    final ok = await showConfirmDialog(
      context,
      title: l.challengeAbandonTitle,
      message: l.challengeAbandonMessage(_nameOf(l, view)),
      confirmLabel: l.challengeAbandon,
    );
    if (ok) await dao.abandon(view.challenge.id);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    final p = view.progress;
    final weekly = view.challenge.period == HabitPeriod.weekly;
    final locale = Localizations.localeOf(context).toString();

    return SectionCard(
      padding: const EdgeInsets.fromLTRB(18, 12, 6, 16),
      children: [
        Row(
          children: [
            _badgeOf(view),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _nameOf(l, view),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.titleMedium,
                  ),
                  Text(
                    p.current == 0
                        ? l.challengeStartsOn(
                            DateFormat.MMMd(locale).format(view.start),
                          )
                        : p.isLastPeriod
                        ? l.challengeTitle(_lengthOf(l, view))
                        : weekly
                        ? l.challengeWeekOf(p.current, p.length)
                        : l.challengeDayOf(p.current, p.length),
                    style: theme.textTheme.bodyMedium?.copyWith(color: muted),
                  ),
                ],
              ),
            ),
            PopupMenuButton<int>(
              tooltip: l.challengeOptions,
              icon: Icon(Icons.more_vert_rounded, color: muted),
              onSelected: (_) => _abandon(context, ref),
              itemBuilder: (_) => [
                PopupMenuItem(value: 0, child: Text(l.challengeAbandon)),
              ],
            ),
          ],
        ),
        const SizedBox(height: 14),
        Padding(
          padding: const EdgeInsets.only(right: 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              MilestoneBar(
                value: p.done,
                length: p.length,
                milestones: challengeMilestones(
                  p.length,
                  view.challenge.period,
                ),
                color: view.isGlobal
                    ? theme.colorScheme.tertiary
                    : _colorOf(view),
              ),
              Text(
                p.isLastPeriod
                    ? (weekly ? l.challengeLastWeek : l.challengeLastDay)
                    : weekly
                    ? l.challengeLeftWeeks(p.left)
                    : l.challengeLeftDays(p.left),
                style: theme.textTheme.labelLarge,
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Aviso de un reto que se cortó.
class FailedChallengeNotice extends ConsumerWidget {
  final ChallengeView view;

  const FailedChallengeNotice({super.key, required this.view});

  Future<void> _restart(BuildContext context, WidgetRef ref) async {
    final l = context.l10n;
    final messenger = ScaffoldMessenger.of(context);
    final dao = ref.read(challengesDaoProvider);
    final c = view.challenge;
    final id = await dao.start(
      habitId: c.habitId,
      length: c.durationDays,
      period: c.period,
      startDate: defaultChallengeStart(ref.read(todayProvider), c.period),
    );
    await dao.review(c.id);
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          id == null ? l.challengeAlreadyActive : l.challengeStarted,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final theme = Theme.of(context);
    final weekly = view.challenge.period == HabitPeriod.weekly;
    final when = weekly
        ? l.challengeFailedWeek(view.failedAt)
        : l.challengeFailedDay(view.failedAt);
    final length = _lengthOf(l, view);

    return SectionCard(
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 10),
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _badgeOf(view, size: 40),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                view.isGlobal
                    ? l.challengeFailedGlobal(length, when)
                    : l.challengeFailedHabit(length, _nameOf(l, view), when),
                style: theme.textTheme.bodyLarge,
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        OverflowBar(
          alignment: MainAxisAlignment.end,
          overflowAlignment: OverflowBarAlignment.end,
          spacing: 8,
          children: [
            TextButton(
              onPressed: () =>
                  ref.read(challengesDaoProvider).review(view.challenge.id),
              child: Text(l.challengeNotNow),
            ),
            if (view.canRestart)
              FilledButton(
                onPressed: () => _restart(context, ref),
                child: Text(l.challengeRestart),
              ),
          ],
        ),
      ],
    );
  }
}

/// Las sugerencias, en una sola card.
class SuggestionsCard extends ConsumerWidget {
  final List<ChallengeSuggestion> suggestions;

  const SuggestionsCard({super.key, required this.suggestions});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final theme = Theme.of(context);
    final habits = {
      for (final h in ref.watch(activeHabitsProvider).value ?? const [])
        h.id: h,
    };

    String text(ChallengeSuggestion s) {
      final name = habits[s.habitId]?.name as String? ?? '';
      final length = habitStreakText(l, s.period, s.length);
      return switch (s.kind) {
        SuggestionKind.keepGoing => l.suggestKeepGoing(
          habitStreakText(l, s.period, s.streak),
          name,
          s.length,
        ),
        SuggestionKind.recover => l.suggestRecover(name, length),
        SuggestionKind.perfectDays => l.suggestPerfectDays(length),
        SuggestionKind.fresh => l.suggestFresh(length, name),
      };
    }

    return SectionCard(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      children: [
        for (final (i, s) in suggestions.indexed) ...[
          if (i > 0)
            Divider(height: 1, color: theme.colorScheme.outlineVariant),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Row(
              children: [
                IconBadge(
                  icon: s.habitId == null
                      ? perfectDaysIcon
                      : habitIconFor(habits[s.habitId]?.icon as String? ?? ''),
                  color: s.habitId == null
                      ? AppColors.spark
                      : habitColorFor(habits[s.habitId]?.color as int? ?? 0),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(text(s), style: theme.textTheme.bodyMedium),
                ),
                const SizedBox(width: 8),
                FilledButton.tonal(
                  onPressed: () => ref
                      .read(challengesDaoProvider)
                      .start(
                        habitId: s.habitId,
                        length: s.length,
                        period: s.period,
                        startDate: s.start,
                      ),
                  child: Text(l.suggestStart),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

/// Retos terminados, colapsados al inicio.
class ChallengeHistory extends StatefulWidget {
  final List<ChallengeView> history;

  const ChallengeHistory({super.key, required this.history});

  @override
  State<ChallengeHistory> createState() => _ChallengeHistoryState();
}

class _ChallengeHistoryState extends State<ChallengeHistory> {
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    final locale = Localizations.localeOf(context).toString();

    return SectionCard(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
      children: [
        Semantics(
          button: true,
          expanded: _open,
          child: InkWell(
            onTap: () => setState(() => _open = !_open),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 14),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      l.challengeHistory,
                      style: theme.textTheme.titleMedium,
                    ),
                  ),
                  Text(
                    '${widget.history.length}',
                    style: theme.textTheme.labelLarge?.copyWith(color: muted),
                  ),
                  const SizedBox(width: 4),
                  Icon(
                    _open
                        ? Icons.expand_less_rounded
                        : Icons.expand_more_rounded,
                    color: muted,
                  ),
                ],
              ),
            ),
          ),
        ),
        if (_open)
          for (final v in widget.history)
            Padding(
              padding: const EdgeInsets.only(bottom: 14),
              child: MergeSemantics(
                child: Row(
                  children: [
                    _badgeOf(v, size: 36),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _nameOf(l, v),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.titleSmall,
                          ),
                          Text(
                            l.challengeTitle(_lengthOf(l, v)),
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: muted,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          v.challenge.status == ChallengeStatus.completed
                              ? l.challengeCompleted
                              : l.challengeReached(
                                  v.failedAt - 1,
                                  v.challenge.durationDays,
                                ),
                          style: theme.textTheme.labelLarge?.copyWith(
                            color:
                                v.challenge.status == ChallengeStatus.completed
                                ? readableOn(
                                    AppColors.success,
                                    theme.colorScheme.surfaceContainerLow,
                                  )
                                : muted,
                          ),
                        ),
                        if (v.challenge.endedAt case final at?)
                          Text(
                            DateFormat.yMMMd(locale).format(at),
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: muted,
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
      ],
    );
  }
}
