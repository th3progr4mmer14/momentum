import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../shared/widgets/momentum_logo.dart';
import '../theme/app_theme.dart';
import 'launch_providers.dart';

/// Fondo de la splash, en los dos temas. Es el `color` de
/// flutter_native_splash en pubspec.yaml.
const Color launchBackground = Color(0xFF0E0D14);

/// Lado del logo en puntos: el mismo de la splash nativa (816 px a 4x).
const double launchLogoSize = 204;

/// Tiempos de la animación de arranque: se ajustan aquí. En orden: anillo,
/// pausa, salto y fade (1.8 s en total).
abstract final class LaunchTimings {
  /// El anillo, del 75% al 100%.
  static const Duration ring = Duration(milliseconds: 900);

  /// El nombre aparece mientras el anillo se completa: cuánto espera y cuánto
  /// tarda. Entre los dos no deben pasar de [ring].
  static const Duration nameDelay = Duration(milliseconds: 200);
  static const Duration name = Duration(milliseconds: 600);

  /// Pausa con el anillo completo.
  static const Duration hold = Duration(milliseconds: 250);
  static const Duration pop = Duration(milliseconds: 250);

  /// Fade hacia la app.
  static const Duration fade = Duration(milliseconds: 400);

  /// Con "reducir movimiento" solo hay este fade.
  static const Duration reducedFade = Duration(milliseconds: 250);

  /// Todo lo que va antes del fade.
  static Duration get intro => ring + hold + pop;
}

/// Tapa la app al arrancar en frío con una copia de la splash nativa: el
/// anillo se completa mientras aparece el nombre, da un pequeño salto y se
/// desvanece. Debajo la app ya está cargando; si no termina a tiempo, el logo
/// la espera quieto.
///
/// Su estado vive lo que vive el proceso: al volver de segundo plano no se
/// repite.
class LaunchOverlay extends ConsumerStatefulWidget {
  /// Lo más que avanza la animación en un frame. Mientras la app carga puede
  /// haber frames lentos: así se retrasa un poco en vez de saltarse pasos.
  static const Duration maxStep = Duration(milliseconds: 34);

  final Widget child;

  const LaunchOverlay({super.key, required this.child});

  @override
  ConsumerState<LaunchOverlay> createState() => _LaunchOverlayState();
}

class _LaunchOverlayState extends ConsumerState<LaunchOverlay>
    with TickerProviderStateMixin {
  late final Ticker _ticker = createTicker(_tick);
  late final _intro = AnimationController(vsync: this);
  late final _fade = AnimationController(vsync: this);
  Duration _last = Duration.zero;

  /// Un tramo de la entrada, de [start] a [start] + [length].
  Animation<double> _during(
    Duration start,
    Duration length, [
    Curve curve = Curves.linear,
  ]) {
    double at(Duration d) =>
        d.inMicroseconds / LaunchTimings.intro.inMicroseconds;
    return CurvedAnimation(
      parent: _intro,
      curve: Interval(at(start), at(start + length), curve: curve),
    );
  }

  late final _ring = Tween(
    begin: MomentumLogoPainter.restingProgress,
    end: 1.0,
  ).animate(_during(Duration.zero, LaunchTimings.ring, Curves.easeInOut));

  late final _name = _during(
    LaunchTimings.nameDelay,
    LaunchTimings.name,
    Curves.easeOut,
  );

  late final _pop =
      TweenSequence([
        TweenSequenceItem(
          tween: Tween(
            begin: 1.0,
            end: 1.07,
          ).chain(CurveTween(curve: Curves.easeOut)),
          weight: 45,
        ),
        TweenSequenceItem(
          tween: Tween(
            begin: 1.07,
            end: 1.0,
          ).chain(CurveTween(curve: Curves.easeInOut)),
          weight: 55,
        ),
      ]).animate(
        _during(LaunchTimings.ring + LaunchTimings.hold, LaunchTimings.pop),
      );

  late final _opacity = ReverseAnimation(
    CurvedAnimation(parent: _fade, curve: Curves.easeOut),
  );

  Duration _fadeLength = LaunchTimings.fade;
  bool _introDone = false;
  bool _leaving = false;
  bool _gone = false;

  @override
  void initState() {
    super.initState();
    ref.listenManual(launchReadyProvider, (_, _) => _leaveIfReady());
    ref.listenManual(launchControllerProvider, (_, _) => _leaveIfReady());
    // Después del primer frame, que es idéntico a la splash nativa.
    WidgetsBinding.instance.addPostFrameCallback((_) => _start());
  }

  /// "Reducir movimiento" (iOS) o "Quitar animaciones" (Android).
  bool get _reduceMotion {
    final features = View.of(context).platformDispatcher.accessibilityFeatures;
    return features.reduceMotion || MediaQuery.disableAnimationsOf(context);
  }

  void _start() {
    if (!mounted || _gone) return;
    if (_reduceMotion) _fadeLength = LaunchTimings.reducedFade;
    if (ref.read(launchControllerProvider) || _reduceMotion) {
      _introDone = true;
      return _leaveIfReady();
    }
    _run();
  }

  void _run() {
    _last = Duration.zero;
    _ticker.start();
  }

  void _tick(Duration elapsed) {
    final delta = elapsed - _last;
    _last = elapsed;
    final step = delta < LaunchOverlay.maxStep ? delta : LaunchOverlay.maxStep;
    final phase = _leaving ? _fade : _intro;
    final length = _leaving ? _fadeLength : LaunchTimings.intro;
    phase.value += step.inMicroseconds / length.inMicroseconds;
    if (phase.value < 1) return;

    _ticker.stop();
    if (_leaving) {
      setState(() => _gone = true);
    } else {
      _introDone = true;
      _leaveIfReady();
    }
  }

  void _leaveIfReady() {
    if (!mounted || _gone || !ref.read(launchReadyProvider)) return;
    if (ref.read(launchControllerProvider)) {
      _ticker.stop();
      setState(() => _gone = true);
    } else if (_introDone && !_leaving) {
      setState(() => _leaving = true);
      _run();
    }
  }

  @override
  void dispose() {
    _ticker.dispose();
    _intro.dispose();
    _fade.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      // La app siempre es el primer hijo: quitar la splash no la reconstruye.
      children: [
        widget.child,
        if (!_gone)
          IgnorePointer(
            ignoring: _leaving, // en el fade ya se puede usar la app
            child: AbsorbPointer(
              child: BlockSemantics(
                child: AnnotatedRegion<SystemUiOverlayStyle>(
                  value: SystemUiOverlayStyle.light,
                  child: FadeTransition(
                    opacity: _opacity,
                    child: ColoredBox(
                      color: launchBackground,
                      // El logo va centrado, como en la splash nativa; el
                      // nombre cuelga debajo sin moverlo.
                      child: Stack(
                        alignment: Alignment.center,
                        children: [
                          ScaleTransition(
                            scale: _pop,
                            child: AnimatedBuilder(
                              animation: _ring,
                              builder: (_, _) => CustomPaint(
                                size: const Size.square(launchLogoSize),
                                painter: MomentumLogoPainter(
                                  progress: _ring.value,
                                ),
                              ),
                            ),
                          ),
                          _LaunchName(animation: _name),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// "Momentum" debajo del logo: aparece subiendo un poco.
class _LaunchName extends StatelessWidget {
  /// Del centro del logo al centro del texto, y cuánto sube.
  static const double _offset = launchLogoSize / 2 + 26;
  static const double _rise = 14;

  final Animation<double> animation;

  const _LaunchName({required this.animation});

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: animation,
      builder: (_, child) => Transform.translate(
        offset: Offset(0, _offset + _rise * (1 - animation.value)),
        child: child,
      ),
      child: FadeTransition(
        opacity: animation,
        child: const Text(
          'Momentum',
          textScaler: TextScaler.noScaling, // es parte del logo
          style: TextStyle(
            fontFamily: AppTheme.fontFamily,
            fontWeight: FontWeight.w700,
            fontSize: 34,
            height: 1.1,
            color: MomentumLogoPainter.letter,
            decoration: TextDecoration.none,
          ),
        ),
      ),
    );
  }
}
