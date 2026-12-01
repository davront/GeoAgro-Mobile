/// Border radius tokens
/// Apple/Notion inspired - subtle rounded corners
class AppRadii {
  AppRadii._();

  static const double none = 0.0;
  static const double sm = 8.0;   // Small (chips)
  static const double md = 16.0;  // Medium (cards, buttons, inputs)
  static const double lg = 20.0;  // Large (modals, sheets)
  static const double xl = 28.0;  // Extra large (special cases)
  static const double full = 9999.0; // Full circle

  // Specific use cases
  static const double button = full;
  static const double chip = full;
  static const double input = 12.0;
  static const double card = 24.0;
  static const double modal = xl;
  static const double sheet = xl;

  // Меню по Glisse: карточка 20, пункт 14
  static const double menu = lg;
  static const double menuItem = 14.0;
}
