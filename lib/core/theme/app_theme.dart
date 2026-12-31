import 'package:flutter/material.dart';

import 'app_colors.dart';
import 'app_tokens.dart';

class AppTheme {
  AppTheme._();

  static const String fontFamily = 'Gabarito';

  static final ThemeData light = _build(_lightScheme);
  static final ThemeData dark = _build(_darkScheme);

  static const _darkScheme = ColorScheme(
    brightness: Brightness.dark,
    primary: AppColors.spark,
    onPrimary: AppColors.ink,
    primaryContainer: Color(0xFF453A17),
    onPrimaryContainer: Color(0xFFFFE9A3),
    secondary: AppColors.darkText,
    onSecondary: AppColors.ink,
    secondaryContainer: AppColors.darkHighest,
    onSecondaryContainer: AppColors.darkText,
    tertiary: AppColors.spark,
    onTertiary: AppColors.ink,
    error: AppColors.errorDark,
    onError: AppColors.ink,
    surface: AppColors.ink,
    onSurface: AppColors.darkText,
    onSurfaceVariant: AppColors.darkMuted,
    surfaceContainerLowest: AppColors.ink,
    surfaceContainerLow: AppColors.darkSurface,
    surfaceContainer: AppColors.darkSurface,
    surfaceContainerHigh: AppColors.darkRaised,
    surfaceContainerHighest: AppColors.darkHighest,
    outline: AppColors.darkMuted,
    outlineVariant: AppColors.darkLine,
    inverseSurface: AppColors.darkText,
    onInverseSurface: AppColors.ink,
    inversePrimary: AppColors.sparkDeep,
    surfaceTint: Colors.transparent,
  );

  static const _lightScheme = ColorScheme(
    brightness: Brightness.light,
    primary: AppColors.lightPrimary,
    onPrimary: Colors.white,
    primaryContainer: Color(0xFFFFE9A3),
    onPrimaryContainer: Color(0xFF3B2A00),
    secondary: AppColors.lightPrimary,
    onSecondary: Colors.white,
    secondaryContainer: AppColors.lightRaised,
    onSecondaryContainer: AppColors.lightText,
    tertiary: AppColors.sparkDeep,
    onTertiary: Colors.white,
    error: AppColors.error,
    onError: Colors.white,
    surface: AppColors.lightBackground,
    onSurface: AppColors.lightText,
    onSurfaceVariant: AppColors.lightMuted,
    surfaceContainerLowest: Colors.white,
    surfaceContainerLow: AppColors.lightSurface,
    surfaceContainer: AppColors.lightSurface,
    surfaceContainerHigh: AppColors.lightRaised,
    surfaceContainerHighest: AppColors.lightHighest,
    outline: AppColors.lightMuted,
    outlineVariant: AppColors.lightLine,
    inverseSurface: AppColors.lightPrimary,
    onInverseSurface: Colors.white,
    inversePrimary: AppColors.spark,
    surfaceTint: Colors.transparent,
  );

  static TextTheme _text(ColorScheme s) {
    TextStyle t(double size, FontWeight w, double height, [double track = 0]) =>
        TextStyle(
          fontFamily: fontFamily,
          fontSize: size,
          fontWeight: w,
          height: height,
          letterSpacing: track,
          color: s.onSurface,
        );
    return TextTheme(
      displaySmall: t(40, FontWeight.w800, 1.05, -0.8),
      headlineLarge: t(34, FontWeight.w800, 1.08, -0.6),
      headlineMedium: t(28, FontWeight.w800, 1.12, -0.4),
      headlineSmall: t(24, FontWeight.w700, 1.15, -0.3),
      titleLarge: t(21, FontWeight.w700, 1.2, -0.2),
      titleMedium: t(18, FontWeight.w700, 1.25),
      titleSmall: t(15.5, FontWeight.w600, 1.3),
      bodyLarge: t(16.5, FontWeight.w400, 1.4),
      bodyMedium: t(15, FontWeight.w400, 1.4),
      bodySmall: t(13.5, FontWeight.w400, 1.35),
      labelLarge: t(15.5, FontWeight.w600, 1.2),
      labelMedium: t(13.5, FontWeight.w600, 1.2),
      labelSmall: t(12, FontWeight.w500, 1.2),
    );
  }

  static ThemeData _build(ColorScheme s) {
    final text = _text(s);
    const control = RoundedRectangleBorder(borderRadius: AppRadii.controlAll);
    const sheet = RoundedRectangleBorder(
      borderRadius: BorderRadius.all(Radius.circular(AppRadii.sheet)),
    );
    InputBorder input(Color c, [double w = 1.5]) => _FieldBorder(
      borderRadius: AppRadii.controlAll,
      borderSide: BorderSide(color: c, width: w),
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: s,
      fontFamily: fontFamily,
      textTheme: text,
      scaffoldBackgroundColor: s.surface,
      splashFactory: InkSparkle.splashFactory,
      appBarTheme: AppBarTheme(
        centerTitle: false,
        elevation: 0,
        scrolledUnderElevation: 0,
        backgroundColor: s.surface,
        foregroundColor: s.onSurface,
        titleTextStyle: text.titleLarge,
      ),
      cardTheme: CardThemeData(
        color: s.surfaceContainerLow,
        elevation: 0,
        margin: EdgeInsets.zero,
        clipBehavior: Clip.antiAlias,
        shape: const RoundedRectangleBorder(borderRadius: AppRadii.cardAll),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: s.surfaceContainerHigh,
        hintStyle: text.bodyLarge?.copyWith(color: s.onSurfaceVariant),
        labelStyle: text.bodyLarge?.copyWith(color: s.onSurfaceVariant),
        floatingLabelStyle: text.labelLarge?.copyWith(color: s.onSurface),
        prefixIconColor: s.onSurfaceVariant,
        border: input(Colors.transparent),
        enabledBorder: input(Colors.transparent),
        focusedBorder: input(s.tertiary, 2),
        errorBorder: input(s.error),
        focusedErrorBorder: input(s.error, 2),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 18,
          vertical: 10,
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          minimumSize: const Size.fromHeight(56),
          elevation: 0,
          backgroundColor: s.primary,
          foregroundColor: s.onPrimary,
          textStyle: text.titleMedium,
          shape: control,
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(64, 48),
          padding: const EdgeInsets.symmetric(horizontal: 20),
          textStyle: text.labelLarge,
          shape: control,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(64, 48),
          foregroundColor: s.onSurface,
          side: BorderSide(color: s.outlineVariant, width: 1.5),
          textStyle: text.labelLarge,
          shape: control,
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          minimumSize: const Size(48, 48),
          foregroundColor: s.onSurface,
          textStyle: text.labelLarge,
          shape: control,
        ),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith(
          (st) => st.contains(WidgetState.selected)
              ? s.onPrimary
              : s.onSurfaceVariant,
        ),
        trackColor: WidgetStateProperty.resolveWith(
          (st) => st.contains(WidgetState.selected)
              ? s.primary
              : s.surfaceContainerHighest,
        ),
        trackOutlineColor: const WidgetStatePropertyAll(Colors.transparent),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: s.surfaceContainerHigh,
        side: BorderSide.none,
        labelStyle: text.labelLarge,
        shape: const StadiumBorder(),
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
      ),
      listTileTheme: ListTileThemeData(
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
        titleTextStyle: text.titleSmall,
        subtitleTextStyle: text.bodySmall?.copyWith(color: s.onSurfaceVariant),
        iconColor: s.onSurface,
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: s.surfaceContainerHigh,
        elevation: 0,
        shape: sheet,
        titleTextStyle: text.titleLarge,
        contentTextStyle: text.bodyMedium,
      ),
      timePickerTheme: TimePickerThemeData(
        backgroundColor: s.surfaceContainerLow,
        dialBackgroundColor: s.surfaceContainerHigh,
        shape: sheet,
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: s.surfaceContainerLow,
        dragHandleColor: s.outlineVariant,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(
            top: Radius.circular(AppRadii.sheet),
          ),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: s.inverseSurface,
        contentTextStyle: text.labelLarge?.copyWith(color: s.onInverseSurface),
        shape: control,
      ),
      tooltipTheme: TooltipThemeData(
        decoration: BoxDecoration(
          color: s.inverseSurface,
          borderRadius: BorderRadius.circular(12),
        ),
        textStyle: text.labelMedium?.copyWith(color: s.onInverseSurface),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        margin: const EdgeInsets.symmetric(horizontal: 24),
      ),
      dividerTheme: DividerThemeData(color: s.outlineVariant, thickness: 1),
      progressIndicatorTheme: ProgressIndicatorThemeData(color: s.tertiary),
      textSelectionTheme: TextSelectionThemeData(
        cursorColor: s.tertiary,
        selectionColor: s.tertiary.withValues(alpha: 0.3),
        selectionHandleColor: s.tertiary,
      ),
    );
  }
}

/// Borde redondeado para campos rellenos: la etiqueta flota DENTRO del campo
/// (con OutlineInputBorder se encima con el borde del relleno).
class _FieldBorder extends OutlineInputBorder {
  const _FieldBorder({super.borderSide, super.borderRadius});

  @override
  bool get isOutline => false;

  @override
  _FieldBorder copyWith({
    BorderSide? borderSide,
    BorderRadius? borderRadius,
    double? gapPadding,
  }) => _FieldBorder(
    borderSide: borderSide ?? this.borderSide,
    borderRadius: borderRadius ?? this.borderRadius,
  );

  @override
  _FieldBorder scale(double t) => _FieldBorder(
    borderSide: borderSide.scale(t),
    borderRadius: borderRadius * t,
  );

  @override
  ShapeBorder? lerpFrom(ShapeBorder? a, double t) => a is _FieldBorder
      ? _FieldBorder(
          borderSide: BorderSide.lerp(a.borderSide, borderSide, t),
          borderRadius: BorderRadius.lerp(a.borderRadius, borderRadius, t)!,
        )
      : super.lerpFrom(a, t);

  @override
  ShapeBorder? lerpTo(ShapeBorder? b, double t) => b is _FieldBorder
      ? _FieldBorder(
          borderSide: BorderSide.lerp(borderSide, b.borderSide, t),
          borderRadius: BorderRadius.lerp(borderRadius, b.borderRadius, t)!,
        )
      : super.lerpTo(b, t);

  /// Sin el hueco que OutlineInputBorder abre para la etiqueta.
  @override
  void paint(
    Canvas canvas,
    Rect rect, {
    double? gapStart,
    double gapExtent = 0,
    double gapPercentage = 0,
    TextDirection? textDirection,
  }) => super.paint(canvas, rect, textDirection: textDirection);
}
