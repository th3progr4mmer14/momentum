<div align="center">

# 🔥 Momentum

**App de hábitos para iPhone hecha en Flutter: rachas, heatmap anual tipo GitHub, retos con medallas, temporizador y widgets.**

Todo vive en el teléfono: sin cuenta, sin servidor y sin internet.

![Flutter](https://img.shields.io/badge/Flutter-3.50-02569B?logo=flutter&logoColor=white)
![Dart](https://img.shields.io/badge/Dart-3.12-0175C2?logo=dart&logoColor=white)
![Riverpod](https://img.shields.io/badge/Estado-Riverpod-5C6BC0)
![Drift](https://img.shields.io/badge/BD-Drift%20%28SQLite%29-6E4AFF)
![Tests](https://img.shields.io/badge/tests-264%20pasando-2EA043)
![Plataforma](https://img.shields.io/badge/plataforma-iOS-lightgrey?logo=apple)

</div>

---

## 📸 Capturas

<table>
  <tr>
    <td align="center"><img src="docs/capturas/habitos-oscuro.png" width="220"/><br/><sub>Hábitos del día</sub></td>
    <td align="center"><img src="docs/capturas/habitos-claro.png" width="220"/><br/><sub>Tema claro</sub></td>
    <td align="center"><img src="docs/capturas/confeti-claro.png" width="220"/><br/><sub>Día completo 🎉</sub></td>
  </tr>
  <tr>
    <td align="center"><img src="docs/capturas/estadisticas-todos-oscuro-1.png" width="220"/><br/><sub>Estadísticas</sub></td>
    <td align="center"><img src="docs/capturas/estadisticas-todos-oscuro-2.png" width="220"/><br/><sub>Patrón semanal y hora pico</sub></td>
    <td align="center"><img src="docs/capturas/estadisticas-habito-claro-1.png" width="220"/><br/><sub>Filtrado por hábito</sub></td>
  </tr>
  <tr>
    <td align="center"><img src="docs/capturas/retos-oscuro-1.png" width="220"/><br/><sub>Retos activos</sub></td>
    <td align="center"><img src="docs/capturas/retos-oscuro-2.png" width="220"/><br/><sub>Medallas</sub></td>
    <td align="center"><img src="docs/capturas/celebracion.png" width="220"/><br/><sub>Celebración</sub></td>
  </tr>
  <tr>
    <td align="center"><img src="docs/capturas/temporizador-corriendo-oscuro.png" width="220"/><br/><sub>Temporizador</sub></td>
    <td align="center"><img src="docs/capturas/formulario-oscuro.png" width="220"/><br/><sub>Crear hábito</sub></td>
    <td align="center"><img src="docs/capturas/widget-grande-y-mediano.png" width="220"/><br/><sub>Widgets</sub></td>
  </tr>
</table>

---

## ✨ Funciones

**Hábitos**
- Tres tipos: **Sí/No**, **contador** (8 vasos, 20 páginas) y **tiempo** (metas en horas y minutos).
- Diarios o semanales, con metas tipo *"Gym 3 días por semana"*.
- Organizados por momento del día (mañana, tarde, noche, cualquier hora).
- Tira de la semana para **registrar días pasados** que se te olvidaron.

**Constancia**
- 🔥 Rachas por hábito y racha global de días perfectos.
- Heatmap anual tipo GitHub, dibujado con un solo `CustomPainter`.
- Estadísticas: % de cumplimiento contra el periodo anterior, patrón por día de la semana y a qué hora sueles cumplir.

**Motivación**
- 🏆 Retos de 7 a 90 días (o personalizados) y sugerencias según tu historial.
- Medallas dibujadas a mano con `CustomPainter`, con celebración, confeti y haptics.
- Las medallas que ya te ganaste se calculan de forma retroactiva, sin lanzarte diez celebraciones de golpe.

**Herramientas**
- ⏱️ Temporizador con cuenta regresiva o cronómetro, que **sigue funcionando aunque cierres la app**.
- 🔔 Recordatorios locales por hábito que **se callan solos cuando ya cumpliste**.
- 📱 Widgets de pantalla de inicio en tres tamaños (WidgetKit + SwiftUI).
- 💾 Respaldo en JSON que se exporta e importa desde Archivos / iCloud Drive.
- Tema oscuro y claro, en español e inglés.

---

## 🛠️ Stack

| Capa | Tecnología |
|---|---|
| UI | Flutter 3.50, Material 3 con design system propio, fuente Gabarito |
| Estado | Riverpod |
| Navegación | go_router (`StatefulShellRoute` para las pestañas) |
| Base de datos | Drift (SQLite) con migraciones versionadas (esquema v6) |
| Gráficas | fl_chart + `CustomPainter` (heatmap y medallas) |
| Notificaciones | flutter_local_notifications + timezone |
| Widgets iOS | home_widget + WidgetKit/SwiftUI vía App Group |
| Respaldo | share_plus + file_picker |
| i18n | gen-l10n (es / en) |

---

## 🧠 Decisiones técnicas

Las partes que más trabajo dieron y cómo se resolvieron:

- **Offline-first y local.** No hay backend ni cuenta. El historial es una fila por hábito por día (`HabitLogs`, con índice único `habitId + day`). El día se guarda como texto `yyyy-MM-dd` para evitar problemas de zona horaria, y así los rangos de fechas se consultan con un simple `BETWEEN`.
- **Migraciones probadas.** El esquema va en la v6. Cada versión tiene su snapshot en `drift_schemas/` y un test que migra desde las versiones anteriores sin perder datos. El formato del respaldo tiene su propia versión, y los respaldos viejos (v1–v5) se siguen importando.
- **Importación segura.** Primero se valida el archivo sin tocar la BD, luego se guarda un respaldo de seguridad automático y al final se reemplaza todo en **una sola transacción**. Si algo falla a la mitad, se hace rollback completo (hay un test que fuerza ese caso).
- **Recordatorios dentro del límite de iOS.** iOS solo permite 64 notificaciones pendientes. Por eso se programan tantos días como quepan (`64 / recordatorios por día`, entre 2 y 30) y se recalculan al abrir la app o al registrar progreso, lo que permite cancelar los de hoy al cumplir la meta.
- **Temporizador resistente.** No depende de un `Timer` que cuente ticks. Guarda la hora de inicio y el acumulado, calcula el tiempo transcurrido con el reloj y restaura el estado aunque el sistema mate la app. Al terminar, una notificación programada registra los minutos.
- **Widgets.** La app escribe un snapshot JSON en el App Group con hoy y los próximos 7 días precalculados, para que el widget cambie de día a medianoche aunque no abras la app.
- **Rendimiento.** Las estadísticas y el heatmap salen de una sola consulta por rango, agrupada en memoria. Los cálculos solo se repiten cuando cambian los datos, el periodo o el filtro.

---

## ✅ Calidad

- **264 tests**: lógica de dominio (rachas, progreso, retos, estadísticas, temporizador), migraciones, respaldo e importación, y pantallas.
- `flutter analyze` sin errores ni warnings.

```bash
flutter test
flutter analyze
```

---

## 🚀 Correrlo

Requisitos: Flutter 3.50+, Xcode 27+ y CocoaPods.

```bash
git clone https://github.com/th3progr4mmer14/momentum.git
cd momentum
flutter pub get
dart run build_runner build   # solo si cambias tablas de Drift
flutter run
```

### Instalar en un iPhone sin App Store

Con una cuenta gratis de Apple la firma dura 7 días. El script limpia, compila en release e instala:

```bash
./tool/install_iphone.sh
```

La primera vez, en el iPhone: **Ajustes → General → VPN y gestión de dispositivos → Confiar**.

---

## 📁 Estructura

Arquitectura *feature-first*: cada feature tiene sus capas `data/`, `domain/` y `presentation/`.

```
lib/
├── core/            # BD (Drift), router, tema, configuración
├── features/
│   ├── habits/      # hábitos, registro, rachas, heatmap
│   ├── stats/       # pestaña de estadísticas
│   ├── challenges/  # retos y medallas
│   ├── timer/       # temporizador
│   ├── reminders/   # notificaciones locales
│   ├── backup/      # exportar / importar JSON
│   ├── home_widget/ # puente con los widgets de iOS
│   └── settings/
├── shared/          # widgets y utilidades compartidas
└── l10n/            # textos es / en
ios/MomentumWidget/  # extensión de widgets (SwiftUI)
```

El proyecto nació de mi plantilla base [`flutter-starter`](https://github.com/th3progr4mmer14/flutter-starter-v2-). Los módulos de monitoreo de la plantilla están apagados desde `lib/core/config/app_modules.dart`. La documentación de la plantilla está en [`docs/STARTER.md`](docs/STARTER.md).

---

## 👤 Autor

**Eduardo Suárez Mollinedo (Molli)**, desarrollador full-stack (Flutter + Java/Spring Boot).

[GitHub @th3progr4mmer14](https://github.com/th3progr4mmer14)
