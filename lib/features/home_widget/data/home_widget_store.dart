import 'package:flutter/foundation.dart';
import 'package:home_widget/home_widget.dart';

/// Grupo que comparten la app y el widget (ver ios/Runner/Runner.entitlements
/// y ios/MomentumWidget).
const String widgetAppGroup = 'group.com.molli.momentum';

/// Clave del JSON en el UserDefaults del grupo.
const String widgetDataKey = 'momentum_widget';

/// `kind` del widget en Swift.
const String widgetKind = 'MomentumWidget';

/// Donde la app deja el resumen que pintan los widgets.
abstract interface class HomeWidgetStore {
  /// Guarda el JSON y pide a WidgetKit que recargue.
  Future<void> save(String json);

  /// Toques en el widget con la app ya abierta (si estaba cerrada, abre en
  /// Hábitos, que es la pantalla inicial).
  Stream<void> get taps;
}

/// Con el paquete home_widget. Solo hay widgets en iOS: en lo demás no hace
/// nada.
class IosHomeWidgetStore implements HomeWidgetStore {
  bool get _supported => !kIsWeb && defaultTargetPlatform == TargetPlatform.iOS;

  @override
  Future<void> save(String json) async {
    if (!_supported) return;
    await HomeWidget.saveWidgetData<String>(
      widgetDataKey,
      json,
      appGroupId: widgetAppGroup,
    );
    await HomeWidget.updateWidget(iOSName: widgetKind);
  }

  @override
  Stream<void> get taps =>
      _supported ? HomeWidget.widgetClicked : const Stream.empty();
}
