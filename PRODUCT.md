# Product

<!-- impeccable:product-schema 1 -->

## Platform

adaptive

## Users

La persona que la creó y gente cercana (amigos, familia). Cada quien la usa en su propio teléfono, con sus propios hábitos. No es una app pública.

El trabajo principal: registrar el avance del día en sus hábitos y ver si está siendo constante.

## Product Purpose

Momentum es una app personal de hábitos. Sirve para definir metas diarias o semanales, registrar el progreso, recibir recordatorios y ver la constancia a lo largo del año.

## Positioning

Todo vive en el teléfono: sin internet, sin cuenta y sin servidor. El respaldo es un archivo que la persona guarda donde quiera. La constancia se ve en rachas y en un heatmap anual tipo GitHub.

## Operating Context

- En iPhone se instala fuera de la App Store, con SideStore o Xcode y una cuenta gratis de Apple; la firma caduca cada 7 días.
- Por eso el respaldo importa: es la forma de no perder el historial si la app se borra.
- Los recordatorios llegan como notificaciones locales; tocarlas abre la lista de hábitos.

## Capabilities and Constraints

- Tipos de hábito: Sí/No, contador (con unidad libre) y tiempo (horas y minutos).
- Periodos: diario y semanal (lunes a domingo).
- Rachas actual y mejor, porcentaje de cumplimiento del año y heatmap por hábito.
- Pantalla "Resumen del año" con selector de año.
- Hasta 5 recordatorios por hábito, con mensaje propio opcional de hasta 80 caracteres.
- Respaldo en JSON: exportar e importar. Importar reemplaza todo.
- Textos en español e inglés.
- Flutter. Se basa en un starter propio con módulos que se encienden o apagan.
- En Android los recordatorios están configurados, pero aún no se ha compilado ni probado.

## Evidence on Hand

No hay testimonios, métricas de uso ni logotipo propio (el icono es el de Flutter). No inventarlos.

## Product Principles

1. Los datos se quedan en el teléfono: ninguna función debe exigir cuenta o internet.
2. Las rachas y el heatmap son parte central de la app, no un extra.

## Accessibility & Inclusion

Sin requisitos definidos todavía.
