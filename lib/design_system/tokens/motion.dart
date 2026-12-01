import 'package:flutter/widgets.dart';

/// Motion tokens for consistent animation timing.
///
/// Usage:
/// ```dart
/// AnimatedContainer(
///   duration: AppMotion.of(context, AppMotion.fast),
///   curve: AppMotion.easeOut,
/// )
/// ```
class AppMotion {
  AppMotion._();

  // ===== DURATIONS =====
  // Анимации интерфейса — не дольше 300 мс.
  static const Duration instant = Duration(milliseconds: 100);
  static const Duration fast = Duration(milliseconds: 150);
  static const Duration normal = Duration(milliseconds: 250);
  static const Duration page = Duration(milliseconds: 300);
  static const Duration pageReverse = Duration(milliseconds: 250);

  /// Только для задержек (ждём инициализацию карты), не для анимаций.
  static const Duration slow = Duration(milliseconds: 400);
  static const Duration shimmer = Duration(milliseconds: 1500);

  // ===== CURVES =====
  static const Curve easeOut = Curves.easeOutCubic;
  static const Curve easeInOut = Curves.easeInOut;

  // ===== SPRINGS (Glisse) =====
  /// Капля таб-бара переезжает на вкладку.
  static const SpringDescription tabSlide =
      SpringDescription(mass: 1, stiffness: 1024, damping: 58.9);

  /// Отпускание после перетаскивания.
  static const SpringDescription drag =
      SpringDescription(mass: 1, stiffness: 2500, damping: 94);

  /// Нажатие стеклянной кнопки: рост и возврат. Пружины с лёгким
  /// перелётом (ζ≈0,6 и 0,37) — только для стекла по Glisse,
  /// обычному UI брать tabSlide/drag/toggle.
  static const SpringDescription pressIn =
      SpringDescription(mass: 1, stiffness: 515, damping: 27.3);
  static const SpringDescription pressOut =
      SpringDescription(mass: 1, stiffness: 250, damping: 11.8);

  /// Подъём линзы таб-бара: при перетаскивании и в покое (ζ≈0,92).
  static const SpringDescription lensLiftDrag =
      SpringDescription(mass: 1, stiffness: 576, damping: 44.2);
  static const SpringDescription lensLiftRest =
      SpringDescription(mass: 1, stiffness: 676, damping: 47.8);

  /// Переключатель.
  static const SpringDescription toggle =
      SpringDescription(mass: 1, stiffness: 1000, damping: 80);

  /// [d] или ноль, если в системе отключены анимации.
  static Duration of(BuildContext context, Duration d) =>
      MediaQuery.maybeDisableAnimationsOf(context) ?? false ? Duration.zero : d;

  // ===== DEBOUNCE =====
  static const int debounceMs = 500;
}
