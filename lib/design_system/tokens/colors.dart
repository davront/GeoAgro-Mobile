import 'package:flutter/material.dart';

/// Color tokens for the application
/// iOS system palette (light + dark), #16A34A fill accent
class AppColors {
  AppColors._();

  // ===== DARK THEME =====
  // Системная тёмная палитра iOS: чёрный фон, карточки #1C1C1E,
  // вложенные поверхности #2C2C2E, разделитель #38383A.
  static const Color darkBackground = Color(0xFF000000);
  static const Color darkSurface = Color(0xFF1C1C1E);
  static const Color darkSurfaceVariant = Color(0xFF1C1C1E); // cards
  static const Color darkTextPrimary = Color(0xFFFFFFFF);
  static const Color darkTextSecondary = Color(0xFFE5E5EA);
  // #98989F: 4,9:1 на #2C2C2E (iOS #8E8E93 даёт 4,3:1).
  static const Color darkTextTertiary = Color(0xFF98989F);
  static const Color darkBorder = Color(0xFF38383A);
  // Разделитель заметен на карточке #1C1C1E (#38383A сливался).
  static const Color darkDivider = Color(0xFF48484A);
  static const Color darkSurfaceElevated = Color(0xFF2C2C2E);
  static const Color darkMuted = Color(0xFF48484A);
  static const Color darkHighlight = Color(0xFF2C2C2E);

  // ===== TINT (iOS system green) =====
  // Точки статусов, переключатели, выбранная вкладка. Заливка кнопок с
  // белым текстом остаётся accentGreen: у системного зелёного контраст
  // с белым 2,2:1.
  static const Color tint = Color(0xFF34C759);
  static const Color tintDark = Color(0xFF30D158);

  // ===== STATUS (iOS system colors, light / dark) =====
  static const Color statusPending = Color(0xFFFF9500);
  static const Color statusPendingDark = Color(0xFFFF9F0A);
  static const Color statusRejected = Color(0xFFFF3B30);
  static const Color statusRejectedDark = Color(0xFFFF453A);
  static const Color statusRecheck = Color(0xFF007AFF);
  static const Color statusRecheckDark = Color(0xFF0A84FF);
  static const Color statusReview = Color(0xFF30B0C7); // iOS teal
  static const Color statusReviewDark = Color(0xFF40C8E0);

  // ===== ТЕКСТОВЫЕ ВАРИАНТЫ (≥4,5:1 на #FFF/#F2F2F7 и #1C1C1E/#2C2C2E) =====
  static const Color statusPendingText = Color(0xFFA35200);
  static const Color statusRejectedText = Color(0xFFC81E1E);
  static const Color statusRejectedTextDark = Color(0xFFFF6961);
  static const Color statusRecheckText = Color(0xFF0062CC);
  static const Color statusRecheckTextDark = Color(0xFF409CFF);
  static const Color statusReviewText = Color(0xFF0E7490);
  static const Color destructive = Color(0xFFD70015);
  static const Color infoDark = Color(0xFF60A5FA);

  // ===== ACCENT COLOR (Green #16A34A) =====
  static const Color accentGreen = Color(0xFF16A34A); // Primary accent
  static const Color accentGreenLight =
      Color(0xFF34D399); // Tailwind emerald-400
  static const Color accentGreenDark =
      Color(0xFF0F7A36); // Tailwind emerald-800

  // ===== SEMANTIC COLORS =====
  // Приглушённые (не iOS-системные) тона — прежние #FF9500/#FF3B30/#007AFF
  // были рассчитаны Apple под алерты на белом фоне и выглядели слишком
  // ярко/кричаще на картах и статусных чипах в B2B agro-приложении.
  static const Color success = Color(0xFF16A34A); // Same as accent
  // Белый текст на #D97706 давал 3,2:1 — заливка темнее, 5:1.
  static const Color warning = Color(0xFFB45309); // Amber-700
  static const Color error = Color(0xFFDC2626); // Red-600
  static const Color info = Color(0xFF0369A1); // Sky-700

  // ===== CHART / STATISTICS COLORS =====
  static const Color chartBlue = Color(0xFF38BDF8); // Sky-400
  static const Color chartRed = Color(0xFFF87171); // Red-400
  static const Color chartTeal = Color(0xFF06B6D4); // Cyan-500
  static const Color chartPurple = Color(0xFF8B5CF6); // Violet-500
  static const Color chartEmerald = Color(0xFF10B981); // Emerald-500
  static const Color chartMint = Color(0xFF38E3A8); // Custom mint

  // ===== LEGACY COLORS (still referenced; remove once call sites migrate) =====
  static const Color white = Color(0xFFFFFFFF);
  static const Color black = Color(0xFF000000);
  static const Color c1E1E1E = Color(0xFF1E1E1E);
  static const Color c1E1E1E70 = Color.fromRGBO(30, 30, 30, 0.7);
  static const Color c1E1E1E90 = Color.fromRGBO(30, 30, 30, 0.9);
  static const Color c28A745 = Color(0xFF28A745);

  // ===== LIGHT THEME =====
  static const Color lightBackground = Color(0xFFF2F2F7); // iOS system gray 6
  static const Color lightSurface = Color(0xFFFFFFFF); // White
  static const Color lightSurfaceVariant = Color(0xFFFFFFFF); // White cards
  static const Color lightTextPrimary = Color(0xFF1C1C1E); // iOS label
  static const Color lightTextSecondary =
      Color(0xFF3C3C43); // iOS secondary label
  static const Color lightTextTertiary =
      Color(0xFF6E6E73); // 5:1 на белом (iOS #8E8E93 даёт 3,3:1)
  static const Color lightBorder = Color(0xFFE5E5EA); // iOS separator
  static const Color lightDivider = Color(0xFFC6C6C8); // iOS opaque separator
  static const Color lightSurfaceElevated = Color(0xFFFFFFFF); // White
  static const Color lightMuted = Color(0xFFD1D1D6); // iOS gray 4
  static const Color lightHighlight = Color(0xFFE5E5EA); // iOS gray 5

  // iOS Blue (for accents in some areas)
  static const Color accentBlue = Color(0xFF0369A1);
  static const Color accentBlueDark = Color(0xFF0C4A6E);
}
