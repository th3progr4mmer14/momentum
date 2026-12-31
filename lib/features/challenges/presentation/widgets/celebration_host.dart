import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/router/app_routes.dart';
import '../../../../core/theme/app_tokens.dart';
import '../../../../l10n/l10n_x.dart';
import '../providers/challenge_providers.dart';
import '../screens/celebration_screen.dart';
import 'new_challenge_sheet.dart';

/// Celebraciones seguidas; las demás van en un aviso discreto.
const int maxCelebrations = 3;

/// Envuelve las pestañas: evalúa retos y medallas, y celebra lo nuevo.
class CelebrationHost extends ConsumerStatefulWidget {
  final Widget child;

  const CelebrationHost({super.key, required this.child});

  @override
  ConsumerState<CelebrationHost> createState() => _CelebrationHostState();
}

class _CelebrationHostState extends ConsumerState<CelebrationHost> {
  /// Ya atendidas en esta sesión: la BD puede tardar un instante en decir
  /// que están vistas.
  final _handled = <String>{};
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    ref.listenManual(challengeSyncProvider, (_, _) {}, fireImmediately: true);
    ref.listenManual(
      unseenMedalsProvider,
      (_, _) => _celebrate(),
      fireImmediately: true,
    );
    ref.listenManual(historyMedalsProvider, (_, count) {
      if (count == 0) return;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        _notice(context.l10n.medalsFromHistory(count));
        ref.read(historyMedalsProvider.notifier).clear();
      });
    }, fireImmediately: true);
  }

  void _notice(String text) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));

  List<UnlockedMedal> _pending() => [
    for (final m in ref.read(unseenMedalsProvider))
      if (!_handled.contains(m.achievement.key)) m,
  ];

  Future<void> _celebrate() async {
    if (_busy || _pending().isEmpty) return;
    _busy = true;
    // Deja que la card termine de encenderse.
    await Future<void>.delayed(AppMotion.fill);

    var another = false;
    while (mounted) {
      final batch = _pending();
      if (batch.isEmpty) break;
      final dao = ref.read(challengesDaoProvider);
      _handled.addAll(batch.map((m) => m.achievement.key));

      for (final m in batch.take(maxCelebrations)) {
        if (!mounted) return;
        final result = await Navigator.of(
          context,
          rootNavigator: true,
        ).push(CelebrationScreen.route(m.medal, m.achievement.habitName));
        another = another || (result ?? false);
        await dao.markSeen([m.achievement.key]);
      }
      final rest = batch.skip(maxCelebrations).toList();
      if (rest.isNotEmpty) {
        await dao.markSeen(rest.map((m) => m.achievement.key));
        if (mounted) _notice(context.l10n.medalsMore(rest.length));
      }
    }
    _busy = false;
    if (another && mounted) {
      context.go(AppRoutes.challenges);
      unawaited(showNewChallengeSheet(context));
    }
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
