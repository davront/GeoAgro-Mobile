import 'package:flutter/material.dart';
import '../tokens/colors.dart';
import '../tokens/radii.dart';
import '../tokens/spacing.dart';
import '../tokens/typography.dart';

/// Тосты внизу экрана. Заливки держат белый текст ≥4,5:1:
/// error #DC2626 4,8 · warning #B45309 5,0 · info #0369A1 5,9 · success #0F7A36 5,4.

enum AppBannerType {
  error,
  warning,
  info,
  success,
}

// ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
// SNACKBAR HELPERS
// ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

class AppSnackBar {
  /// Единственный тост приложения. Новый сразу заменяет текущий;
  /// контекст после await может быть уже снят — тогда молча выходим.
  /// Тост с действием тоже закрывается по [duration]; с TalkBack он ждёт
  /// действия, иначе до кнопки не успеть добраться.
  static ScaffoldFeatureController<SnackBar, SnackBarClosedReason>? show(
    BuildContext context, {
    required String message,
    AppBannerType type = AppBannerType.info,
    String? actionLabel,
    VoidCallback? onAction,
    Duration duration = const Duration(seconds: 4),
  }) {
    if (!context.mounted) return null;
    final messenger = ScaffoldMessenger.maybeOf(context);
    if (messenger == null) return null;
    final config = _getSnackBarConfig(type);
    final hasAction = actionLabel != null && onAction != null;

    messenger.hideCurrentSnackBar();
    return messenger.showSnackBar(
      SnackBar(
        content: Row(
          children: [
            Icon(
              config.icon,
              color: config.iconColor,
              size: 20,
            ),
            const SizedBox(width: AppSpacing.ms),
            Expanded(
              child: Text(
                message,
                style: AppTypography.secondary(context)
                    .copyWith(color: AppColors.white),
              ),
            ),
          ],
        ),
        backgroundColor: config.backgroundColor,
        action: actionLabel != null && onAction != null
            ? SnackBarAction(
                label: actionLabel,
                textColor: AppColors.white,
                onPressed: onAction,
              )
            : null,
        duration: duration,
        persist: hasAction && MediaQuery.accessibleNavigationOf(context),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadii.input),
        ),
      ),
    );
  }

  static void error(
    BuildContext context, {
    required String message,
    String? actionLabel,
    VoidCallback? onAction,
  }) {
    show(
      context,
      message: message,
      type: AppBannerType.error,
      actionLabel: actionLabel,
      onAction: onAction,
    );
  }

  static void success(
    BuildContext context, {
    required String message,
  }) {
    show(
      context,
      message: message,
      type: AppBannerType.success,
    );
  }

  static void warning(
    BuildContext context, {
    required String message,
  }) {
    show(
      context,
      message: message,
      type: AppBannerType.warning,
    );
  }

  static void info(
    BuildContext context, {
    required String message,
  }) {
    show(
      context,
      message: message,
      type: AppBannerType.info,
    );
  }

  static _SnackBarConfig _getSnackBarConfig(AppBannerType type) {
    switch (type) {
      case AppBannerType.error:
        return _SnackBarConfig(
          backgroundColor: AppColors.error,
          iconColor: AppColors.white,
          icon: Icons.error_outline,
        );
      case AppBannerType.warning:
        return _SnackBarConfig(
          backgroundColor: AppColors.warning,
          iconColor: AppColors.white,
          icon: Icons.warning_amber_outlined,
        );
      case AppBannerType.info:
        return _SnackBarConfig(
          backgroundColor: AppColors.info,
          iconColor: AppColors.white,
          icon: Icons.info_outline,
        );
      case AppBannerType.success:
        return _SnackBarConfig(
          backgroundColor: AppColors.accentGreenDark,
          iconColor: AppColors.white,
          icon: Icons.check_circle_outline,
        );
    }
  }
}

class _SnackBarConfig {
  final Color backgroundColor;
  final Color iconColor;
  final IconData icon;

  _SnackBarConfig({
    required this.backgroundColor,
    required this.iconColor,
    required this.icon,
  });
}

