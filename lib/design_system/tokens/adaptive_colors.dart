import 'package:flutter/material.dart';
import 'colors.dart';

/// Theme-aware color accessor.
///
/// Usage: `context.colors.background` instead of `AppColors.darkBackground`.
/// Это [ThemeExtension] в ThemeData обеих тем: при смене темы цвета
/// перетекают вместе с Material (lerp), а не перескакивают на середине.
class AdaptiveColors extends ThemeExtension<AdaptiveColors> {
  /// Тёмная ли тема; при lerp переключается на середине, как brightness.
  final bool isDark;

  // ─── Backgrounds ─────────────────────────────────────────────
  final Color background;
  final Color surface;
  final Color surfaceVariant;
  final Color surfaceElevated;
  final Color highlight;

  // ─── Text ────────────────────────────────────────────────────
  final Color textPrimary;
  final Color textSecondary;
  final Color textTertiary;

  // ─── Borders & Dividers ──────────────────────────────────────
  final Color border;
  final Color divider;
  final Color muted;
  /// Inner divider color (inside cards).
  final Color cardDivider;

  // ─── Tint & status ───────────────────────────────────────────
  final Color tint;
  final Color statusPending;
  final Color statusRejected;
  final Color statusRecheck;
  final Color statusReview;

  // ─── Текст и кнопки (≥4,5:1 в обеих темах) ───────────────────
  /// Зелёный для текста, иконок, ссылок и TextButton.
  final Color accent;
  final Color statusPendingText;
  final Color statusRejectedText;
  final Color statusRecheckText;
  final Color statusReviewText;
  final Color error;
  final Color info;
  final Color destructive;
  /// Фон полей ввода и чипов.
  final Color fieldFill;
  /// Дорожка выключенного свитча (Glisse --lg-track).
  final Color switchTrack;
  /// Граница контролов (выключенный свитч и т.п.), ≥3:1 к фону.
  final Color controlBorder;
  /// Дорожка и бегунок сегментов (Glisse).
  final Color segmentTrack;
  final Color segmentThumb;

  // ─── Материал шторок и меню (Glisse --lg-surface) ────────────
  final Color floatingSurface;
  final Color floatingEdge;
  final Color floatingShadow;
  /// Подсветка пункта меню под пальцем (Glisse --lg-highlight).
  final Color menuHighlight;

  // ─── Liquid glass (Glisse --lg-glass*, только плавающие слои) ───
  /// Заливка стекла: панель вкладок, кнопки над картой.
  final Color glassFill;
  /// Стекло под пальцем (--lg-glass-active).
  final Color glassActive;
  /// «Капля» под выбранной вкладкой (--lg-selection).
  final Color glassDrop;
  /// Выбранная вкладка на стекле с каплей: ≥4,5:1 (accent на светлом
  /// стекле с каплей даёт 4,1:1).
  final Color tabSelected;
  /// Кромка стекла 0,5 px (--lg-edge).
  final Color glassEdge;
  /// Тень стекла `0 1 3` (--lg-drop); в тёмной теме её нет.
  final Color glassShadow;
  /// Линза таб-бара (Glisse --lg-lens / --lg-lens-drop).
  final Color lensFill;
  final Color lensDrop;

  // ─── Прочее, что раньше выбиралось через isDark ──────────────
  /// Бледная заливка tint: аватары, выбранные плашки.
  final Color tintWash;
  /// Блик шиммера скелетонов.
  final Color shimmerHighlight;
  /// Поле ввода внутри диалога: в тёмной теме fieldFill = фон диалога.
  final Color dialogFieldFill;

  const AdaptiveColors._({
    required this.isDark,
    required this.background,
    required this.surface,
    required this.surfaceVariant,
    required this.surfaceElevated,
    required this.highlight,
    required this.textPrimary,
    required this.textSecondary,
    required this.textTertiary,
    required this.border,
    required this.divider,
    required this.muted,
    required this.cardDivider,
    required this.tint,
    required this.statusPending,
    required this.statusRejected,
    required this.statusRecheck,
    required this.statusReview,
    required this.accent,
    required this.statusPendingText,
    required this.statusRejectedText,
    required this.statusRecheckText,
    required this.statusReviewText,
    required this.error,
    required this.info,
    required this.destructive,
    required this.fieldFill,
    required this.switchTrack,
    required this.controlBorder,
    required this.segmentTrack,
    required this.segmentThumb,
    required this.floatingSurface,
    required this.floatingEdge,
    required this.floatingShadow,
    required this.menuHighlight,
    required this.glassFill,
    required this.glassActive,
    required this.glassDrop,
    required this.tabSelected,
    required this.glassEdge,
    required this.glassShadow,
    required this.lensFill,
    required this.lensDrop,
    required this.tintWash,
    required this.shimmerHighlight,
    required this.dialogFieldFill,
  });

  static const light = AdaptiveColors._(
    isDark: false,
    background: AppColors.lightBackground,
    surface: AppColors.lightSurface,
    surfaceVariant: AppColors.lightSurfaceVariant,
    surfaceElevated: AppColors.lightSurfaceElevated,
    highlight: AppColors.lightHighlight,
    textPrimary: AppColors.lightTextPrimary,
    textSecondary: AppColors.lightTextSecondary,
    textTertiary: AppColors.lightTextTertiary,
    border: AppColors.lightBorder,
    divider: AppColors.lightDivider,
    muted: AppColors.lightMuted,
    cardDivider: AppColors.lightBorder,
    tint: AppColors.tint,
    statusPending: AppColors.statusPending,
    statusRejected: AppColors.statusRejected,
    statusRecheck: AppColors.statusRecheck,
    statusReview: AppColors.statusReview,
    accent: AppColors.accentGreenDark,
    statusPendingText: AppColors.statusPendingText,
    statusRejectedText: AppColors.statusRejectedText,
    statusRecheckText: AppColors.statusRecheckText,
    statusReviewText: AppColors.statusReviewText,
    error: AppColors.statusRejectedText,
    info: AppColors.info,
    destructive: AppColors.destructive,
    fieldFill: AppColors.lightBackground,
    switchTrack: Color(0x4D3B3B42),
    controlBorder: Color(0xFF767680),
    segmentTrack: Color(0x1F767680),
    segmentThumb: Colors.white,
    floatingSurface: Color(0xDBFAFAFC),
    floatingEdge: Color(0x14000000),
    floatingShadow: Color(0x1F191923),
    menuHighlight: Color(0x173C3C43),
    glassFill: Color(0x99FFFFFF),
    glassActive: Color(0xD9ECECF0),
    glassDrop: Color(0x1A000000),
    tabSelected: Color(0xFF0B6B2F),
    glassEdge: Color(0x14000000),
    glassShadow: Color(0x0F000000),
    lensFill: Color(0x08000000),
    lensDrop: Color(0x1C000000),
    tintWash: Color(0x2434C759), // tint 14%
    shimmerHighlight: AppColors.lightSurfaceVariant,
    dialogFieldFill: AppColors.lightBackground,
  );

  static const dark = AdaptiveColors._(
    isDark: true,
    background: AppColors.darkBackground,
    surface: AppColors.darkSurface,
    surfaceVariant: AppColors.darkSurfaceVariant,
    surfaceElevated: AppColors.darkSurfaceElevated,
    highlight: AppColors.darkHighlight,
    textPrimary: AppColors.darkTextPrimary,
    textSecondary: AppColors.darkTextSecondary,
    textTertiary: AppColors.darkTextTertiary,
    border: AppColors.darkBorder,
    divider: AppColors.darkDivider,
    muted: AppColors.darkMuted,
    cardDivider: AppColors.darkDivider,
    tint: AppColors.tintDark,
    statusPending: AppColors.statusPendingDark,
    statusRejected: AppColors.statusRejectedDark,
    statusRecheck: AppColors.statusRecheckDark,
    statusReview: AppColors.statusReviewDark,
    accent: AppColors.tintDark,
    statusPendingText: AppColors.statusPendingDark,
    statusRejectedText: AppColors.statusRejectedTextDark,
    statusRecheckText: AppColors.statusRecheckTextDark,
    statusReviewText: AppColors.statusReviewDark,
    error: AppColors.statusRejectedTextDark,
    info: AppColors.infoDark,
    destructive: AppColors.statusRejectedTextDark,
    fieldFill: AppColors.darkSurfaceElevated,
    switchTrack: Color(0x4DEBEBF5),
    controlBorder: Color(0xFF7C7C80),
    segmentTrack: Color(0x3D767680),
    segmentThumb: Color(0x4DEBEBF5),
    floatingSurface: Color(0xDB1C1C1F),
    floatingEdge: Color(0x21FFFFFF),
    floatingShadow: Color(0x61000000),
    menuHighlight: Color(0x21EBEBF5),
    glassFill: Color(0x9E282828),
    glassActive: Color(0x9E464646),
    glassDrop: Color(0x25FFFFFF),
    tabSelected: AppColors.tintDark,
    glassEdge: Color(0x14FFFFFF),
    glassShadow: Color(0x00000000),
    lensFill: Color(0x0EFFFFFF),
    lensDrop: Color(0x00000000),
    tintWash: Color(0x2E30D158), // tintDark 18%
    shimmerHighlight: AppColors.darkMuted,
    dialogFieldFill: Color(0xFF3A3A3C), // surfaceContainerHighest
  );

  /// Все темы приложения идут через AppTheme с расширением. Тема без него
  /// (`Theme(data: ThemeData(...))`) вернула бы скачок цветов на t=0.5 —
  /// в debug это ошибка, в release — fallback по brightness.
  factory AdaptiveColors.of(BuildContext context) {
    final theme = Theme.of(context);
    final ext = theme.extension<AdaptiveColors>();
    assert(ext != null,
        'ThemeData без AdaptiveColors: используйте AppTheme.light/dark');
    return ext ?? (theme.brightness == Brightness.dark ? dark : light);
  }

  // ─── Производные и общие для обеих тем ───────────────────
  Color get statusApproved => tint;
  Color get statusApprovedText => accent;

  /// Заливка кнопок под белый текст (5,4:1) в обеих темах.
  Color get accentFill => AppColors.accentGreenDark;
  Color get onAccent => AppColors.white;

  /// Muted icon tint that adapts to theme.
  /// #8E8E93 давал 2,9:1 на #F2F2F7 — берём третичный текст.
  Color get iconSecondary => textTertiary;

  /// Карточки плоские: отделяются тоном и отступом, без тени и рамки.
  List<BoxShadow> get cardShadow => const [];
  Border? get cardBorder => null;

  /// Тень приподнятой карточки; в тёмной теме прозрачная, как у стекла.
  List<BoxShadow> get elevatedShadows => [
        BoxShadow(
          color: glassShadow,
          blurRadius: 12,
          offset: const Offset(0, 4),
        ),
      ];

  /// Тень под шторкой/меню (Glisse: 0 12 40).
  List<BoxShadow> get floatingShadows => [
        BoxShadow(
          color: floatingShadow,
          blurRadius: 40,
          offset: const Offset(0, 12),
        ),
      ];

  @override
  AdaptiveColors copyWith({
    bool? isDark,
    Color? background,
    Color? surface,
    Color? surfaceVariant,
    Color? surfaceElevated,
    Color? highlight,
    Color? textPrimary,
    Color? textSecondary,
    Color? textTertiary,
    Color? border,
    Color? divider,
    Color? muted,
    Color? cardDivider,
    Color? tint,
    Color? statusPending,
    Color? statusRejected,
    Color? statusRecheck,
    Color? statusReview,
    Color? accent,
    Color? statusPendingText,
    Color? statusRejectedText,
    Color? statusRecheckText,
    Color? statusReviewText,
    Color? error,
    Color? info,
    Color? destructive,
    Color? fieldFill,
    Color? switchTrack,
    Color? controlBorder,
    Color? segmentTrack,
    Color? segmentThumb,
    Color? floatingSurface,
    Color? floatingEdge,
    Color? floatingShadow,
    Color? menuHighlight,
    Color? glassFill,
    Color? glassActive,
    Color? glassDrop,
    Color? tabSelected,
    Color? glassEdge,
    Color? glassShadow,
    Color? lensFill,
    Color? lensDrop,
    Color? tintWash,
    Color? shimmerHighlight,
    Color? dialogFieldFill,
  }) =>
      AdaptiveColors._(
        isDark: isDark ?? this.isDark,
        background: background ?? this.background,
        surface: surface ?? this.surface,
        surfaceVariant: surfaceVariant ?? this.surfaceVariant,
        surfaceElevated: surfaceElevated ?? this.surfaceElevated,
        highlight: highlight ?? this.highlight,
        textPrimary: textPrimary ?? this.textPrimary,
        textSecondary: textSecondary ?? this.textSecondary,
        textTertiary: textTertiary ?? this.textTertiary,
        border: border ?? this.border,
        divider: divider ?? this.divider,
        muted: muted ?? this.muted,
        cardDivider: cardDivider ?? this.cardDivider,
        tint: tint ?? this.tint,
        statusPending: statusPending ?? this.statusPending,
        statusRejected: statusRejected ?? this.statusRejected,
        statusRecheck: statusRecheck ?? this.statusRecheck,
        statusReview: statusReview ?? this.statusReview,
        accent: accent ?? this.accent,
        statusPendingText: statusPendingText ?? this.statusPendingText,
        statusRejectedText: statusRejectedText ?? this.statusRejectedText,
        statusRecheckText: statusRecheckText ?? this.statusRecheckText,
        statusReviewText: statusReviewText ?? this.statusReviewText,
        error: error ?? this.error,
        info: info ?? this.info,
        destructive: destructive ?? this.destructive,
        fieldFill: fieldFill ?? this.fieldFill,
        switchTrack: switchTrack ?? this.switchTrack,
        controlBorder: controlBorder ?? this.controlBorder,
        segmentTrack: segmentTrack ?? this.segmentTrack,
        segmentThumb: segmentThumb ?? this.segmentThumb,
        floatingSurface: floatingSurface ?? this.floatingSurface,
        floatingEdge: floatingEdge ?? this.floatingEdge,
        floatingShadow: floatingShadow ?? this.floatingShadow,
        menuHighlight: menuHighlight ?? this.menuHighlight,
        glassFill: glassFill ?? this.glassFill,
        glassActive: glassActive ?? this.glassActive,
        glassDrop: glassDrop ?? this.glassDrop,
        tabSelected: tabSelected ?? this.tabSelected,
        glassEdge: glassEdge ?? this.glassEdge,
        glassShadow: glassShadow ?? this.glassShadow,
        lensFill: lensFill ?? this.lensFill,
        lensDrop: lensDrop ?? this.lensDrop,
        tintWash: tintWash ?? this.tintWash,
        shimmerHighlight: shimmerHighlight ?? this.shimmerHighlight,
        dialogFieldFill: dialogFieldFill ?? this.dialogFieldFill,
      );

  @override
  AdaptiveColors lerp(AdaptiveColors? other, double t) {
    if (other == null) return this;
    Color c(Color a, Color b) => Color.lerp(a, b, t)!;
    return AdaptiveColors._(
      isDark: t < 0.5 ? isDark : other.isDark,
      background: c(background, other.background),
      surface: c(surface, other.surface),
      surfaceVariant: c(surfaceVariant, other.surfaceVariant),
      surfaceElevated: c(surfaceElevated, other.surfaceElevated),
      highlight: c(highlight, other.highlight),
      textPrimary: c(textPrimary, other.textPrimary),
      textSecondary: c(textSecondary, other.textSecondary),
      textTertiary: c(textTertiary, other.textTertiary),
      border: c(border, other.border),
      divider: c(divider, other.divider),
      muted: c(muted, other.muted),
      cardDivider: c(cardDivider, other.cardDivider),
      tint: c(tint, other.tint),
      statusPending: c(statusPending, other.statusPending),
      statusRejected: c(statusRejected, other.statusRejected),
      statusRecheck: c(statusRecheck, other.statusRecheck),
      statusReview: c(statusReview, other.statusReview),
      accent: c(accent, other.accent),
      statusPendingText: c(statusPendingText, other.statusPendingText),
      statusRejectedText: c(statusRejectedText, other.statusRejectedText),
      statusRecheckText: c(statusRecheckText, other.statusRecheckText),
      statusReviewText: c(statusReviewText, other.statusReviewText),
      error: c(error, other.error),
      info: c(info, other.info),
      destructive: c(destructive, other.destructive),
      fieldFill: c(fieldFill, other.fieldFill),
      switchTrack: c(switchTrack, other.switchTrack),
      controlBorder: c(controlBorder, other.controlBorder),
      segmentTrack: c(segmentTrack, other.segmentTrack),
      segmentThumb: c(segmentThumb, other.segmentThumb),
      floatingSurface: c(floatingSurface, other.floatingSurface),
      floatingEdge: c(floatingEdge, other.floatingEdge),
      floatingShadow: c(floatingShadow, other.floatingShadow),
      menuHighlight: c(menuHighlight, other.menuHighlight),
      glassFill: c(glassFill, other.glassFill),
      glassActive: c(glassActive, other.glassActive),
      glassDrop: c(glassDrop, other.glassDrop),
      tabSelected: c(tabSelected, other.tabSelected),
      glassEdge: c(glassEdge, other.glassEdge),
      glassShadow: c(glassShadow, other.glassShadow),
      lensFill: c(lensFill, other.lensFill),
      lensDrop: c(lensDrop, other.lensDrop),
      tintWash: c(tintWash, other.tintWash),
      shimmerHighlight: c(shimmerHighlight, other.shimmerHighlight),
      dialogFieldFill: c(dialogFieldFill, other.dialogFieldFill),
    );
  }
}

/// Extension on [BuildContext] for convenient access to [AdaptiveColors].
///
/// ```dart
/// // Before:
/// color: design_colors.AppColors.darkBackground
/// // After:
/// color: context.colors.background
/// ```
extension AdaptiveColorsExtension on BuildContext {
  AdaptiveColors get colors => AdaptiveColors.of(this);
}
