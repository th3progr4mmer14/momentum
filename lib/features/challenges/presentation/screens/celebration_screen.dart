import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../l10n/l10n_x.dart';
import '../../../../shared/widgets/confetti_burst.dart';
import '../../../habits/presentation/habit_style.dart';
import '../../domain/medals.dart';
import '../challenge_text.dart';
import '../widgets/medal_art.dart';

/// Pantalla completa al ganar una medalla. Siempre a oscuras, para que el
/// color lo ponga la medalla. Regresa true con "Empezar otro reto".
class CelebrationScreen extends StatefulWidget {
  final Medal medal;
  final String? habitName;

  const CelebrationScreen({super.key, required this.medal, this.habitName});

  static Route<bool> route(Medal medal, String? habitName) =>
      PageRouteBuilder<bool>(
        fullscreenDialog: true,
        transitionDuration: const Duration(milliseconds: 260),
        pageBuilder: (_, _, _) =>
            CelebrationScreen(medal: medal, habitName: habitName),
        transitionsBuilder: (_, animation, _, child) =>
            FadeTransition(opacity: animation, child: child),
      );

  @override
  State<CelebrationScreen> createState() => _CelebrationScreenState();
}

class _CelebrationScreenState extends State<CelebrationScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1700),
  );
  late final Animation<double> _scale = Tween(begin: 0.3, end: 1.0).animate(
    CurvedAnimation(
      parent: _controller,
      curve: const Interval(0, 0.45, curve: Curves.easeOutBack),
    ),
  );
  late final Animation<double> _shine = CurvedAnimation(
    parent: _controller,
    curve: const Interval(0.45, 1, curve: Curves.easeInOut),
  );
  final _confetti = GlobalKey<ConfettiBurstState>();
  final _haptics = <Timer>[];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (MediaQuery.disableAnimationsOf(context)) {
        _controller.value = 1;
      } else {
        _controller.forward();
      }
      _confetti.currentState?.play();
      HapticFeedback.heavyImpact();
      for (final ms in const [140, 280]) {
        _haptics.add(
          Timer(Duration(milliseconds: ms), HapticFeedback.heavyImpact),
        );
      }
    });
  }

  @override
  void dispose() {
    for (final t in _haptics) {
      t.cancel();
    }
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Theme(
    data: AppTheme.dark,
    child: AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Builder(builder: _build),
    ),
  );

  Widget _build(BuildContext context) {
    final l = context.l10n;
    final theme = Theme.of(context);
    final medal = widget.medal;
    final isChallenge = medal.category == MedalCategory.challenge;

    return Scaffold(
      backgroundColor: AppColors.ink,
      body: Stack(
        children: [
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(28, 24, 28, 20),
              child: Column(
                children: [
                  Expanded(
                    child: Center(
                      child: SingleChildScrollView(
                        child: Semantics(
                          liveRegion: true,
                          child: Column(
                            children: [
                              AnimatedBuilder(
                                animation: _controller,
                                builder: (_, _) => Transform.scale(
                                  scale: _scale.value,
                                  child: MedalArt(
                                    medal: medal,
                                    size: 236,
                                    shine: _shine.value,
                                  ),
                                ),
                              ),
                              const SizedBox(height: 36),
                              Text(
                                l.celebrationTitle,
                                textAlign: TextAlign.center,
                                style: theme.textTheme.headlineLarge?.copyWith(
                                  fontSize: 40,
                                ),
                              ),
                              const SizedBox(height: 10),
                              Text(
                                medalEarned(l, medal, widget.habitName),
                                textAlign: TextAlign.center,
                                style: theme.textTheme.titleMedium?.copyWith(
                                  color: theme.colorScheme.onSurfaceVariant,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      onPressed: () => Navigator.of(context).pop(false),
                      child: Text(l.celebrationContinue),
                    ),
                  ),
                  if (isChallenge)
                    Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: TextButton(
                        onPressed: () => Navigator.of(context).pop(true),
                        child: Text(l.celebrationAnother),
                      ),
                    ),
                ],
              ),
            ),
          ),
          Positioned.fill(
            child: ConfettiBurst(key: _confetti, colors: habitColors),
          ),
        ],
      ),
    );
  }
}
