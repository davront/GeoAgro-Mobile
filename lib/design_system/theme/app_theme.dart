import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../tokens/adaptive_colors.dart';
import '../tokens/colors.dart';
import '../tokens/radii.dart';
import '../tokens/spacing.dart';
import '../tokens/typography.dart';

/// Тема собирается из tokens/* — тех же значений, что у context.colors.
/// Светлая и тёмная отличаются только палитрой (AdaptiveColors + _Palette).
class AppTheme {
  AppTheme._();

  static ThemeData get light => _build(AdaptiveColors.light);
  static ThemeData get dark => _build(AdaptiveColors.dark);

  static ThemeData _build(AdaptiveColors p) {
    final cs = p.scheme;
    final text = AppTypography.textTheme(cs);
    final menuShape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(AppRadii.menu),
      side: BorderSide(color: p.floatingEdge, width: 0.5),
    );
    final fieldBorder = OutlineInputBorder(
      borderRadius: BorderRadius.circular(AppRadii.input),
      borderSide: BorderSide.none,
    );
    OutlineInputBorder outlined(Color c, double w) => OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadii.input),
          borderSide: BorderSide(color: c, width: w),
        );
    const minButton = Size(88, AppSpacing.minTouchTarget);
    const buttonPadding = EdgeInsets.symmetric(
      horizontal: AppSpacing.buttonPaddingHorizontal,
      vertical: AppSpacing.buttonPaddingVertical,
    );
    final buttonText = text.labelLarge;
    const stadium = StadiumBorder();
    final fillStyle = FilledButton.styleFrom(
      backgroundColor: p.accentFill,
      foregroundColor: AppColors.white,
      disabledBackgroundColor: p.accentFill.withValues(alpha: 0.35),
      disabledForegroundColor: AppColors.white.withValues(alpha: 0.7),
      elevation: 0,
      shadowColor: Colors.transparent,
      padding: buttonPadding,
      minimumSize: minButton,
      shape: stadium,
      textStyle: buttonText,
    );
    final textStyle = TextButton.styleFrom(
      foregroundColor: p.accent,
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.ms,
      ),
      minimumSize: minButton,
      shape: stadium,
      textStyle: buttonText,
    );
    final menuStyle = MenuStyle(
      backgroundColor: WidgetStatePropertyAll(p.floatingSurface),
      surfaceTintColor: const WidgetStatePropertyAll(Colors.transparent),
      shadowColor: WidgetStatePropertyAll(p.floatingShadow),
      elevation: const WidgetStatePropertyAll(8),
      padding: const WidgetStatePropertyAll(EdgeInsets.all(6)),
      shape: WidgetStatePropertyAll(menuShape),
    );

    return ThemeData(
      useMaterial3: true,
      brightness: cs.brightness,
      colorScheme: cs,
      // context.colors перетекает при смене темы вместе с Material.
      extensions: [p],
      fontFamily: AppTypography.fontFamily,
      textTheme: text,
      scaffoldBackgroundColor: p.background,
      canvasColor: p.background,

      appBarTheme: AppBarTheme(
        backgroundColor: p.background,
        foregroundColor: cs.onSurface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: true,
        titleTextStyle: text.titleMedium!.copyWith(fontWeight: AppTypography.semibold),
        iconTheme: IconThemeData(color: cs.onSurface, size: 24),
        systemOverlayStyle: p.isDark
            ? SystemUiOverlayStyle.light
            : SystemUiOverlayStyle.dark,
      ),

      cardTheme: CardThemeData(
        color: cs.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        shadowColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadii.card),
        ),
        margin: EdgeInsets.zero,
      ),

      // Поле тоном fieldFill отличается от карточки; фокус — зелёная рамка.
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: p.fieldFill,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.inputPaddingHorizontal,
          vertical: AppSpacing.inputPaddingVertical,
        ),
        border: fieldBorder,
        enabledBorder: fieldBorder,
        disabledBorder: fieldBorder,
        focusedBorder: outlined(p.accent, 2),
        errorBorder: outlined(p.error, 1.5),
        focusedErrorBorder: outlined(p.error, 2),
        hintStyle: text.bodyLarge!.copyWith(color: cs.onSurfaceVariant),
        labelStyle: text.bodyMedium!.copyWith(color: cs.onSurfaceVariant),
        floatingLabelStyle: text.bodyMedium!.copyWith(color: p.accent),
        helperStyle: text.bodySmall,
        errorStyle: text.bodySmall!.copyWith(color: p.error),
        prefixIconColor: cs.onSurfaceVariant,
        suffixIconColor: cs.onSurfaceVariant,
      ),

      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: p.accentFill,
          foregroundColor: AppColors.white,
          elevation: 0,
          shadowColor: Colors.transparent,
          padding: buttonPadding,
          minimumSize: minButton,
          shape: stadium,
          textStyle: buttonText,
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(style: fillStyle),
      textButtonTheme: TextButtonThemeData(style: textStyle),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: p.accent,
          side: BorderSide(color: p.accent, width: 1.5),
          padding: buttonPadding,
          minimumSize: minButton,
          shape: stadium,
          textStyle: buttonText,
        ),
      ),
      iconButtonTheme: IconButtonThemeData(
        style: IconButton.styleFrom(
          foregroundColor: cs.onSurface,
          minimumSize:
              const Size(AppSpacing.minTouchTarget, AppSpacing.minTouchTarget),
          iconSize: 24,
        ),
      ),

      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: p.accentFill,
        foregroundColor: AppColors.white,
        elevation: 2,
        highlightElevation: 4,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadii.lg),
        ),
        iconSize: 24,
      ),

      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: cs.surface,
        indicatorColor: cs.primaryContainer,
        elevation: 0,
        labelTextStyle: WidgetStateProperty.resolveWith((states) =>
            text.labelSmall!.copyWith(
              color: states.contains(WidgetState.selected)
                  ? p.accent
                  : cs.onSurfaceVariant,
            )),
        iconTheme: WidgetStateProperty.resolveWith((states) => IconThemeData(
              size: 24,
              color: states.contains(WidgetState.selected)
                  ? p.accent
                  : cs.onSurfaceVariant,
            )),
      ),

      chipTheme: ChipThemeData(
        backgroundColor: p.fieldFill,
        selectedColor: cs.primaryContainer,
        disabledColor: p.fieldFill.withValues(alpha: 0.35),
        checkmarkColor: p.accent,
        deleteIconColor: cs.onSurfaceVariant,
        labelStyle: text.labelMedium,
        secondaryLabelStyle: text.labelMedium!.copyWith(color: p.accent),
        side: BorderSide.none,
        shape: const StadiumBorder(),
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.ms,
          vertical: AppSpacing.sm,
        ),
      ),

      // Разделитель должен быть заметен на карточке.
      dividerTheme: DividerThemeData(
        color: p.divider,
        thickness: 0.5,
        space: 1,
      ),

      listTileTheme: ListTileThemeData(
        tileColor: Colors.transparent,
        selectedTileColor: cs.primaryContainer,
        selectedColor: p.accent,
        textColor: cs.onSurface,
        iconColor: cs.onSurfaceVariant,
        titleTextStyle: text.bodyLarge,
        subtitleTextStyle: text.bodyMedium!.copyWith(color: cs.onSurfaceVariant),
        minTileHeight: AppSpacing.minTouchTarget,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.md,
          vertical: AppSpacing.xs,
        ),
        minLeadingWidth: 24,
      ),

      drawerTheme: DrawerThemeData(
        backgroundColor: cs.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 1,
        shadowColor: Colors.transparent,
        shape: const RoundedRectangleBorder(),
      ),

      dialogTheme: DialogThemeData(
        backgroundColor: cs.surfaceContainerHigh,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        shadowColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadii.modal),
        ),
        titleTextStyle: text.headlineLarge,
        contentTextStyle: text.bodyLarge!.copyWith(color: p.textSecondary),
        // По краю контента (24, как contentPadding M3): кнопки не
        // выступают за текст.
        actionsPadding: const EdgeInsets.fromLTRB(
            AppSpacing.lg, 0, AppSpacing.lg, AppSpacing.md),
      ),

      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: cs.surface,
        modalBackgroundColor: cs.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        shadowColor: Colors.transparent,
        dragHandleColor: p.muted,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadii.sheet)),
        ),
      ),

      snackBarTheme: SnackBarThemeData(
        backgroundColor: cs.inverseSurface,
        contentTextStyle: text.bodyMedium!.copyWith(color: cs.onInverseSurface),
        actionTextColor: cs.inversePrimary,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadii.input),
        ),
        behavior: SnackBarBehavior.floating,
      ),

      // Меню по Glisse: материал surface, радиус 20, кромка 0,5, под кнопкой.
      popupMenuTheme: PopupMenuThemeData(
        color: p.floatingSurface,
        surfaceTintColor: Colors.transparent,
        shadowColor: p.floatingShadow,
        elevation: 8,
        shape: menuShape,
        menuPadding: const EdgeInsets.all(6),
        position: PopupMenuPosition.under,
        textStyle: text.bodyLarge,
        labelTextStyle: WidgetStatePropertyAll(text.bodyLarge),
      ),
      menuTheme: MenuThemeData(style: menuStyle),
      dropdownMenuTheme: DropdownMenuThemeData(
        menuStyle: menuStyle,
        textStyle: text.bodyLarge,
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: p.fieldFill,
          border: fieldBorder,
          enabledBorder: fieldBorder,
          focusedBorder: outlined(p.accent, 2),
        ),
      ),
      menuButtonTheme: MenuButtonThemeData(
        style: ButtonStyle(
          minimumSize: const WidgetStatePropertyAll(
              Size(AppSpacing.minTouchTarget, AppSpacing.minTouchTarget)),
          padding: const WidgetStatePropertyAll(
              EdgeInsets.symmetric(horizontal: AppSpacing.ms)),
          shape: const WidgetStatePropertyAll(RoundedRectangleBorder(
            borderRadius: BorderRadius.all(Radius.circular(AppRadii.menuItem)),
          )),
          overlayColor: WidgetStatePropertyAll(p.menuHighlight),
          textStyle: WidgetStatePropertyAll(text.bodyLarge),
        ),
      ),

      datePickerTheme: DatePickerThemeData(
        backgroundColor: cs.surfaceContainerHigh,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadii.modal),
        ),
        headerForegroundColor: cs.onSurface,
        headerHeadlineStyle: text.headlineMedium,
        weekdayStyle: text.bodySmall,
        dayStyle: text.bodyMedium,
        dayForegroundColor: WidgetStateProperty.resolveWith((s) =>
            s.contains(WidgetState.selected)
                ? AppColors.white
                : s.contains(WidgetState.disabled)
                    ? cs.onSurface.withValues(alpha: 0.38)
                    : cs.onSurface),
        dayBackgroundColor: WidgetStateProperty.resolveWith((s) =>
            s.contains(WidgetState.selected) ? p.accentFill : null),
        todayForegroundColor: WidgetStateProperty.resolveWith((s) =>
            s.contains(WidgetState.selected) ? AppColors.white : p.accent),
        todayBackgroundColor: WidgetStateProperty.resolveWith((s) =>
            s.contains(WidgetState.selected) ? p.accentFill : null),
        todayBorder: BorderSide(color: p.accent),
        yearForegroundColor: WidgetStateProperty.resolveWith((s) =>
            s.contains(WidgetState.selected) ? AppColors.white : cs.onSurface),
        yearBackgroundColor: WidgetStateProperty.resolveWith((s) =>
            s.contains(WidgetState.selected) ? p.accentFill : null),
        cancelButtonStyle: textStyle,
        confirmButtonStyle: textStyle,
      ),

      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: p.accent,
        linearTrackColor: p.fieldFill,
        circularTrackColor: Colors.transparent,
      ),

      // Свитч по Glisse: белый бегунок, включённая дорожка — яркий tint
      // (#34C759 / #30D158, решение пользователя). Выключенная дорожка
      // светлая, поэтому граница controlBorder держит 3:1.
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith((s) =>
            s.contains(WidgetState.disabled)
                ? AppColors.white.withValues(alpha: 0.35)
                : AppColors.white),
        trackColor: WidgetStateProperty.resolveWith((s) {
          final on = s.contains(WidgetState.selected);
          final c = on ? p.tint : p.switchTrack;
          return s.contains(WidgetState.disabled)
              ? c.withValues(alpha: c.a * 0.35)
              : c;
        }),
        trackOutlineColor: WidgetStateProperty.resolveWith((s) {
          if (s.contains(WidgetState.selected)) return Colors.transparent;
          return s.contains(WidgetState.disabled)
              ? p.controlBorder.withValues(alpha: 0.35)
              : p.controlBorder;
        }),
        trackOutlineWidth: const WidgetStatePropertyAll(1),
        materialTapTargetSize: MaterialTapTargetSize.padded,
      ),

      checkboxTheme: CheckboxThemeData(
        fillColor: WidgetStateProperty.resolveWith((s) =>
            s.contains(WidgetState.selected) ? p.accent : Colors.transparent),
        checkColor: WidgetStatePropertyAll(p.onAccentText),
        side: BorderSide(color: p.controlBorder, width: 2),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4)),
      ),

      radioTheme: RadioThemeData(
        fillColor: WidgetStateProperty.resolveWith((s) =>
            s.contains(WidgetState.selected) ? p.accent : p.controlBorder),
      ),

      textSelectionTheme: TextSelectionThemeData(
        cursorColor: p.accent,
        selectionColor: p.accent.withValues(alpha: 0.3),
        selectionHandleColor: p.accent,
      ),
    );
  }
}

/// Палитра темы: те же токены, что у context.colors, плюс ColorScheme.
extension _Palette on AdaptiveColors {
  /// Галочка на accent: на светло-зелёном тёмной темы нужна чёрная.
  Color get onAccentText => isDark ? AppColors.black : AppColors.white;

  ColorScheme get scheme => isDark
      ? const ColorScheme(
          brightness: Brightness.dark,
          primary: AppColors.accentGreenDark,
          onPrimary: AppColors.white,
          primaryContainer: Color(0xFF0F4A2B),
          onPrimaryContainer: AppColors.accentGreenLight,
          secondary: AppColors.tintDark,
          onSecondary: AppColors.black,
          secondaryContainer: Color(0xFF0F4A2B),
          onSecondaryContainer: AppColors.accentGreenLight,
          tertiary: AppColors.infoDark,
          onTertiary: AppColors.black,
          error: AppColors.statusRejectedTextDark,
          onError: AppColors.black,
          errorContainer: Color(0xFF5C1A1A),
          onErrorContainer: Color(0xFFFFB4AB),
          surface: AppColors.darkSurface,
          onSurface: AppColors.darkTextPrimary,
          onSurfaceVariant: AppColors.darkTextTertiary,
          surfaceTint: Colors.transparent,
          surfaceContainerLowest: AppColors.darkBackground,
          surfaceContainerLow: AppColors.darkSurface,
          surfaceContainer: AppColors.darkSurface,
          surfaceContainerHigh: AppColors.darkSurfaceElevated,
          surfaceContainerHighest: Color(0xFF3A3A3C),
          outline: Color(0xFF7C7C80),
          outlineVariant: AppColors.darkDivider,
          shadow: AppColors.black,
          scrim: AppColors.black,
          inverseSurface: AppColors.lightSurface,
          onInverseSurface: AppColors.lightTextPrimary,
          inversePrimary: AppColors.accentGreenDark,
        )
      : const ColorScheme(
          brightness: Brightness.light,
          primary: AppColors.accentGreenDark,
          onPrimary: AppColors.white,
          primaryContainer: Color(0xFFD1FAE5),
          onPrimaryContainer: Color(0xFF064E3B),
          secondary: AppColors.accentGreenDark,
          onSecondary: AppColors.white,
          secondaryContainer: Color(0xFFD1FAE5),
          onSecondaryContainer: Color(0xFF064E3B),
          tertiary: AppColors.info,
          onTertiary: AppColors.white,
          error: AppColors.statusRejectedText,
          onError: AppColors.white,
          errorContainer: Color(0xFFFEE2E2),
          onErrorContainer: Color(0xFF7F1D1D),
          surface: AppColors.lightSurface,
          onSurface: AppColors.lightTextPrimary,
          onSurfaceVariant: AppColors.lightTextTertiary,
          surfaceTint: Colors.transparent,
          surfaceContainerLowest: AppColors.lightSurface,
          surfaceContainerLow: AppColors.lightSurface,
          surfaceContainer: AppColors.lightBackground,
          surfaceContainerHigh: AppColors.lightSurface,
          surfaceContainerHighest: AppColors.lightBorder,
          outline: Color(0xFF767680),
          outlineVariant: AppColors.lightDivider,
          shadow: AppColors.black,
          scrim: AppColors.black,
          inverseSurface: AppColors.darkSurfaceElevated,
          onInverseSurface: AppColors.darkTextPrimary,
          inversePrimary: AppColors.tintDark,
        );
}
