/// Spacing tokens for consistent layout
/// Apple/Notion inspired - 8px base unit
class AppSpacing {
  AppSpacing._();

  // Base unit: 8px
  static const double xs = 4.0;   // 0.5x
  static const double sm = 8.0;   // 1x
  static const double ms = 12.0;  // 1.5x
  static const double md = 16.0;  // 2x
  static const double ml = 20.0;  // 2.5x
  static const double lg = 24.0;  // 3x
  static const double xl = 32.0;  // 4x
  static const double xxl = 40.0; // 5x
  static const double xxxl = 48.0; // 6x

  // Specific use cases
  static const double cardPadding = md;
  static const double screenPadding = ms; // 12: на 360 dp тексту в карточке больше места
  static const double sectionSpacing = lg;
  static const double itemSpacing = sm;
  static const double iconTextGap = sm;

  // Input field spacing
  static const double inputPaddingHorizontal = md; // 16
  static const double inputPaddingVertical = ms; // 12
  static const double formFieldGap = md; // 16

  // Buttons
  static const double buttonPaddingHorizontal = ml; // 20
  static const double buttonPaddingVertical = ms; // 12

  /// Минимальная зона нажатия, dp (без .r).
  static const double minTouchTarget = 48.0;
}
