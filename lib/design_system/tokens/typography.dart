import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

/// Единая шкала типографики. Размеры заданы в логических px,
/// .sp применяется внутри — снаружи fontSize не переопределять.
/// Из этой же шкалы собирается textTheme темы ([textTheme]).
/// Одноимённые с textTheme методы (bodyLarge, headlineSmall, labelSmall…)
/// совпадают с ним по размеру и цвету, кроме старых алиасов bodySmall /
/// bodyMedium / labelLarge. Вторичный 14 — [secondary], 12 — [caption].
class AppTypography {
  AppTypography._();

  // Шрифт зарегистрирован в pubspec (assets/fonts/Inter-*.ttf)
  static const String fontFamily = 'Inter';

  // Font sizes
  static const double fontSizeXs = 12.0;
  static const double fontSizeSm = 14.0;
  static const double fontSizeBase = 16.0;
  static const double fontSizeLg = 18.0;
  static const double fontSizeXl = 20.0;
  static const double fontSize2xl = 24.0;
  static const double fontSize3xl = 28.0;
  static const double fontSize4xl = 34.0;

  // Font weights
  static const FontWeight regular = FontWeight.w400;
  static const FontWeight medium = FontWeight.w500;
  static const FontWeight semibold = FontWeight.w600;
  static const FontWeight bold = FontWeight.w700;

  // Line heights
  static const double lineHeightTight = 1.2;
  static const double lineHeightNormal = 1.4;

  static TextStyle _s(double size, FontWeight weight, Color color,
          {double height = lineHeightNormal}) =>
      TextStyle(
        fontFamily: fontFamily,
        // Не мельче 12 dp: на 360 dp .sp ужимает шаг 12 до ~10.
        fontSize: math.max(size.sp, fontSizeXs),
        fontWeight: weight,
        height: height,
        color: color,
      );

  static ColorScheme _cs(BuildContext context) => Theme.of(context).colorScheme;

  // Text styles
  static TextStyle headline2(BuildContext context) =>
      _s(fontSize3xl, bold, _cs(context).onSurface, height: lineHeightTight);

  static TextStyle headline3(BuildContext context) =>
      _s(fontSize2xl, semibold, _cs(context).onSurface);

  static TextStyle title(BuildContext context) =>
      _s(fontSizeXl, semibold, _cs(context).onSurface);

  static TextStyle headlineMedium(BuildContext context) =>
      _s(fontSizeLg, semibold, _cs(context).onSurface);

  /// 16, semibold — выделенный текст
  static TextStyle headlineSmall(BuildContext context) =>
      _s(fontSizeBase, semibold, _cs(context).onSurface);

  static TextStyle bodyLarge(BuildContext context) =>
      _s(fontSizeBase, regular, _cs(context).onSurface);

  static TextStyle body(BuildContext context) => bodyLarge(context);

  /// Текст поля ввода
  static TextStyle input(BuildContext context) => bodyLarge(context);

  /// 14, вторичный цвет
  static TextStyle secondary(BuildContext context) =>
      _s(fontSizeSm, regular, _cs(context).onSurfaceVariant);

  // Старые имена [secondary]/[button]: в textTheme bodySmall — 12,
  // bodyMedium — onSurface, labelLarge — onSurface. Удалить, когда
  // в фичах не останется вызовов.
  static TextStyle bodySmall(BuildContext context) => secondary(context);
  static TextStyle bodyMedium(BuildContext context) => secondary(context);

  /// 12, вторичный цвет
  static TextStyle caption(BuildContext context) =>
      _s(fontSizeXs, regular, _cs(context).onSurfaceVariant);

  /// Текст кнопки с заливкой (цвет onPrimary)
  static TextStyle button(BuildContext context) =>
      _s(fontSizeBase, semibold, _cs(context).onPrimary);

  static TextStyle labelLarge(BuildContext context) => button(context);

  static TextStyle labelSmall(BuildContext context) =>
      _s(fontSizeXs, medium, _cs(context).onSurfaceVariant);

  /// textTheme для ThemeData из той же шкалы.
  static TextTheme textTheme(ColorScheme cs) => TextTheme(
        displayLarge:
            _s(fontSize4xl, bold, cs.onSurface, height: lineHeightTight),
        displayMedium:
            _s(fontSize3xl, bold, cs.onSurface, height: lineHeightTight),
        displaySmall: _s(fontSize2xl, semibold, cs.onSurface),
        headlineLarge: _s(fontSizeXl, semibold, cs.onSurface),
        headlineMedium: _s(fontSizeLg, semibold, cs.onSurface),
        headlineSmall: _s(fontSizeBase, semibold, cs.onSurface),
        titleLarge: _s(fontSizeLg, semibold, cs.onSurface),
        titleMedium: _s(fontSizeBase, medium, cs.onSurface),
        titleSmall: _s(fontSizeSm, medium, cs.onSurface),
        bodyLarge: _s(fontSizeBase, regular, cs.onSurface),
        bodyMedium: _s(fontSizeSm, regular, cs.onSurface),
        bodySmall: _s(fontSizeXs, regular, cs.onSurfaceVariant),
        labelLarge: _s(fontSizeBase, semibold, cs.onSurface),
        labelMedium: _s(fontSizeSm, medium, cs.onSurface),
        labelSmall: _s(fontSizeXs, medium, cs.onSurfaceVariant),
      );
}
