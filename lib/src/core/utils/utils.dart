import 'package:flutter/material.dart';
import 'package:agro_employee_public/design_system/components/banners.dart';
import 'package:agro_employee_public/design_system/tokens/colors.dart';

sealed class Utils {
  /// Проверить, является ли файл изображением формата JPEG/JPG
  static bool isValidImageFormat(String filePath) {
    final extension = filePath.toLowerCase().split('.').last;
    return extension == 'jpg' || extension == 'jpeg';
  }

  /// Тост через [AppSnackBar]; тип выбирается по цвету, который
  /// передают старые вызовы (error / warning / accentGreen / success).
  static void fireTopSnackBar(
    String msg,
    Color bgColor,
    BuildContext context, {
    Duration duration = const Duration(seconds: 3),
  }) {
    final type = bgColor == AppColors.error ||
            bgColor == AppColors.statusRejected ||
            bgColor == AppColors.destructive
        ? AppBannerType.error
        : bgColor == AppColors.warning || bgColor == AppColors.statusPending
            ? AppBannerType.warning
            : bgColor == AppColors.accentGreen ||
                    bgColor == AppColors.accentGreenDark ||
                    bgColor == AppColors.success ||
                    bgColor == AppColors.tint
                ? AppBannerType.success
                : AppBannerType.info;
    AppSnackBar.show(context, message: msg, type: type, duration: duration);
  }
}
