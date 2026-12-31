import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:momentum/core/launch/launch_overlay.dart';
import 'package:momentum/core/launch/launch_providers.dart';
import 'package:momentum/shared/widgets/momentum_logo.dart';

class Ready extends Notifier<bool> {
  @override
  bool build() => true;

  void set(bool v) => state = v;
}

final readyProvider = NotifierProvider<Ready, bool>(Ready.new);

void main() {
  late ProviderContainer container;
  late int taps;

  Future<void> pumpApp(
    WidgetTester tester, {
    bool ready = true,
    bool direct = false,
  }) async {
    tester.view.physicalSize = const Size(402, 874);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    taps = 0;
    container = ProviderContainer(
      overrides: [
        launchReadyProvider.overrideWith((ref) => ref.watch(readyProvider)),
        launchControllerProvider.overrideWith(() => LaunchController(direct)),
      ],
    );
    addTearDown(container.dispose);
    container.read(readyProvider.notifier).set(ready);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          builder: (_, child) => LaunchOverlay(child: child!),
          home: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => taps++,
            child: const Text('Hábitos'),
          ),
        ),
      ),
    );
  }

  final logo = find.byWidgetPredicate(
    (w) => w is CustomPaint && w.painter is MomentumLogoPainter,
  );
  double progress(WidgetTester t) =>
      (t.widget<CustomPaint>(logo).painter! as MomentumLogoPainter).progress;
  double opacity(WidgetTester t) => t
      .widget<FadeTransition>(
        find.ancestor(of: logo, matching: find.byType(FadeTransition)).first,
      )
      .opacity
      .value;
  double scale(WidgetTester t) => t
      .widget<ScaleTransition>(
        find.ancestor(of: logo, matching: find.byType(ScaleTransition)).first,
      )
      .scale
      .value;

  final name = find.text('Momentum');
  double nameOpacity(WidgetTester t) => t
      .widget<FadeTransition>(
        find.ancestor(of: name, matching: find.byType(FadeTransition)).first,
      )
      .opacity
      .value;

  /// Avanza en frames de 10 ms, como en un teléfono (cada frame tiene tope).
  Future<void> run(WidgetTester t, int ms) async {
    for (var i = 0; i < ms; i += 10) {
      await t.pump(const Duration(milliseconds: 10));
    }
  }

  test('dura 1.8 s y el nombre cabe en lo que tarda el anillo', () {
    expect(
      LaunchTimings.intro + LaunchTimings.fade,
      const Duration(milliseconds: 1800),
    );
    expect(
      LaunchTimings.nameDelay + LaunchTimings.name,
      lessThanOrEqualTo(LaunchTimings.ring),
    );
    expect(LaunchTimings.reducedFade, lessThan(LaunchTimings.fade));
  });

  testWidgets('primer frame como la splash; anillo y nombre, pausa, salto y '
      'fade', (tester) async {
    await pumpApp(tester);
    expect(tester.getSize(logo), const Size.square(204));
    expect(tester.getCenter(logo), const Offset(201, 437));
    expect((progress(tester), scale(tester), opacity(tester)), (0.75, 1, 1));
    expect(nameOpacity(tester), 0, reason: 'la splash nativa no trae texto');
    final nameStart = tester.getCenter(name).dy;

    await tester.pump();
    await run(tester, 450); // mitad del anillo
    expect(progress(tester), closeTo(0.875, 0.005)); // ease-in-out
    expect(nameOpacity(tester), inExclusiveRange(0, 1));
    expect(tester.getCenter(name).dy, lessThan(nameStart));
    await tester.tapAt(const Offset(200, 200));
    expect(taps, 0, reason: 'aún tapa la app');

    await run(tester, 450); // 900: anillo completo
    expect(progress(tester), closeTo(1, 1e-6));
    expect(nameOpacity(tester), 1);
    expect(tester.getCenter(name).dx, 201);
    expect(tester.getTopLeft(name).dy, greaterThan(437 + 80 + 12));

    await run(tester, 240); // 1140: sigue la pausa
    expect((scale(tester), opacity(tester)), (1, 1));
    await run(tester, 120); // 1260: punto alto del salto
    expect(scale(tester), closeTo(1.07, 0.005));
    expect(opacity(tester), 1);

    await run(tester, 150); // 1410: empieza el fade
    await tester.pump();
    await run(tester, 200);
    expect(scale(tester), 1);
    expect(opacity(tester), inExclusiveRange(0, 1));
    await tester.tapAt(const Offset(200, 200));
    expect(taps, 1, reason: 'en el fade ya se puede usar');

    await run(tester, 210);
    await tester.pump();
    expect(logo, findsNothing);
    expect(name, findsNothing);
  });

  testWidgets('un frame lento no se salta la animación', (tester) async {
    await pumpApp(tester);
    await tester.pump();
    await tester.pump(const Duration(seconds: 2));
    expect(progress(tester), lessThan(0.85));
    expect(opacity(tester), 1);
    await tester.pumpAndSettle();
    expect(logo, findsNothing);
  });

  testWidgets('si la app no está lista, espera quieto y sin spinner', (
    tester,
  ) async {
    await pumpApp(tester, ready: false);
    await tester.pump();
    await run(tester, 1410);
    await tester.pump(const Duration(seconds: 5));
    expect((progress(tester), scale(tester), opacity(tester)), (1, 1, 1));
    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(tester.hasRunningAnimations, isFalse);

    container.read(readyProvider.notifier).set(true);
    await tester.pump();
    await tester.pumpAndSettle();
    expect(logo, findsNothing);
  });

  testWidgets('reducir movimiento: solo el fade', (tester) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(reduceMotion: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    await pumpApp(tester);
    await tester.pump();
    await run(tester, 100);
    expect((progress(tester), scale(tester)), (0.75, 1));
    expect(nameOpacity(tester), 0);
    expect(opacity(tester), inExclusiveRange(0, 1));
    await run(tester, 160);
    await tester.pump();
    expect(logo, findsNothing);
  });

  testWidgets('desde un widget o notificación entra directo', (tester) async {
    await pumpApp(tester, direct: true);
    await tester.pump();
    expect(logo, findsNothing);
  });

  testWidgets('directo pero cargando: logo quieto hasta que haya datos', (
    tester,
  ) async {
    await pumpApp(tester, direct: true, ready: false);
    await tester.pump(const Duration(seconds: 1));
    expect((progress(tester), opacity(tester)), (0.75, 1));
    container.read(readyProvider.notifier).set(true);
    await tester.pump();
    await tester.pump();
    expect(logo, findsNothing);
  });

  testWidgets('el aviso del toque llega a media animación: la corta', (
    tester,
  ) async {
    await pumpApp(tester);
    await tester.pump();
    await run(tester, 200);
    container.read(launchControllerProvider.notifier).enterDirectly();
    await tester.pump();
    await tester.pump();
    expect(logo, findsNothing);
    await tester.pumpAndSettle();
  });

  testWidgets('volver de segundo plano no la repite', (tester) async {
    await pumpApp(tester);
    await tester.pumpAndSettle();
    expect(logo, findsNothing);
    for (final s in [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.paused,
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(s);
    }
    await tester.pump();
    expect(logo, findsNothing);
  });

  testWidgets('el logo dibujado es igual al PNG de la splash nativa', (
    tester,
  ) async {
    await tester.runAsync(() async {
      const n = launchLogoSize * 3; // @3x
      Future<Uint8List> pixels(void Function(Canvas) paint) async {
        final recorder = ui.PictureRecorder();
        final canvas = Canvas(recorder)
          ..drawColor(launchBackground, BlendMode.src);
        paint(canvas);
        final image = await recorder.endRecording().toImage(
          n.toInt(),
          n.toInt(),
        );
        return (await image.toByteData())!.buffer.asUint8List();
      }

      final codec = await ui.instantiateImageCodec(
        File(
          'ios/Runner/Assets.xcassets/LaunchImage.imageset/LaunchImage@3x.png',
        ).readAsBytesSync(),
      );
      final png = (await codec.getNextFrame()).image;
      expect(png.width, n);

      final a = await pixels((c) => c.drawImage(png, Offset.zero, Paint()));
      Future<double> different({double shift = 0}) async {
        final b = await pixels((c) {
          c.translate(shift, 0);
          const MomentumLogoPainter().paint(c, const Size.square(n));
        });
        var count = 0;
        for (var i = 0; i < a.length; i += 4) {
          final far = [
            for (var k = 0; k < 3; k++) (a[i + k] - b[i + k]).abs(),
          ].any((d) => d > 40);
          if (far) count++;
        }
        return count / (a.length / 4);
      }

      // Solo cambia el suavizado de los bordes; moverlo 1 px ya se nota.
      final same = await different();
      expect(same, lessThan(0.006));
      expect(await different(shift: 1), greaterThan(same * 2));
    });
  });
}
