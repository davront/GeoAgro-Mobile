import 'package:flutter/material.dart';

/// Responsive Design Utilities
///
/// Provides breakpoints and utilities for responsive layouts
/// Breakpoints follow Material Design guidelines
class Responsive {
  Responsive._();

  // ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
  // BREAKPOINTS (Material Design 3)
  // ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

  /// Compact (phones in portrait) - up to 600dp
  static const double compact = 600;

  /// Medium (tablets in portrait, phones in landscape) - 600-840dp
  static const double medium = 840;

  /// Expanded (tablets in landscape, desktops) - 840-1200dp
  static const double expanded = 1200;

  /// Large (large tablets, desktops) - 1600dp+
  static const double large = 1600;

  // ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
  // WIDTH CLASS CHECKS
  // ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

  /// Is compact width? (phones in portrait)
  static bool isCompact(BuildContext context) {
    return MediaQuery.sizeOf(context).width < compact;
  }

  /// Is medium width? (tablets in portrait, phones in landscape)
  static bool isMedium(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    return width >= compact && width < expanded;
  }

  /// Is expanded width? (tablets in landscape, small desktops)
  static bool isExpanded(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    return width >= expanded && width < large;
  }

  // ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
  // LAYOUT HELPERS
  // ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

  /// Get number of columns for grid layouts
  /// - Compact и medium: 2 колонки (на телефоне экраны сетку не строят,
  ///   там список)
  /// - Expanded: 3 колонки
  /// - Шире: 4 колонки
  static int getGridColumns(BuildContext context) {
    if (isCompact(context) || isMedium(context)) return 2;
    if (isExpanded(context)) return 3;
    return 4;
  }

  /// Get maximum content width for centered layouts
  static double getMaxContentWidth(BuildContext context) {
    if (isCompact(context)) return double.infinity;
    if (isMedium(context)) return 720;
    if (isExpanded(context)) return 960;
    return 1200;
  }

  /// Should show sidebar navigation?
  /// - Mobile: false (use bottom nav or drawer)
  /// - Tablet: depends on orientation and preference
  /// - Desktop: true
  static bool shouldShowSidebar(BuildContext context) {
    return MediaQuery.sizeOf(context).width >= expanded;
  }
}
