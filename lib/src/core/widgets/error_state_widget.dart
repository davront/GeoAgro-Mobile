import 'package:flutter/material.dart';
import 'package:agro_employee_public/design_system/tokens/adaptive_colors.dart';
import 'package:agro_employee_public/design_system/tokens/spacing.dart';
import 'package:agro_employee_public/design_system/tokens/typography.dart';
import 'package:agro_employee_public/localization/app_strings.dart';
import 'package:agro_employee_public/src/core/utils/uz_text.dart';

class ErrorStateWidget extends StatelessWidget {
  final String errorMessage;
  final VoidCallback onTap;

  /// Вторая кнопка под «Qayta urinib köriş» (напр. настройки GPS).
  final Widget? secondary;
  const ErrorStateWidget(
      {super.key,
      required this.errorMessage,
      required this.onTap,
      this.secondary});

  /// Иконка по тексту ошибки: сеть, сервер, доступ, «не найдено».
  static IconData _iconFor(String message) {
    // Ключ одинаков для старого и нового алфавита (ответы сервера и наши тексты).
    final m = uzSearchKey(message);
    if (m.contains('internet') ||
        m.contains('tarmoq') ||
        m.contains('ulanish')) {
      return Icons.wifi_off_rounded;
    }
    if (m.contains('server')) return Icons.cloud_off_rounded;
    if (m.contains('gps') || m.contains('joylash') || m.contains('radius')) {
      return Icons.location_off_rounded;
    }
    if (m.contains('ruxsat')) return Icons.lock_outline_rounded;
    if (m.contains('topilmadi')) return Icons.search_off_rounded;
    return Icons.error_outline_rounded;
  }

  @override
  Widget build(BuildContext context) {
    // Скролл: при крупном шрифте и на коротком экране кнопка не уходит
    // за край.
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 480),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                _iconFor(errorMessage),
                size: 48,
                color: context.colors.textTertiary,
              ),
              const SizedBox(height: AppSpacing.md),
              Text(
                errorMessage,
                textAlign: TextAlign.center,
                style: AppTypography.bodyLarge(context).copyWith(
                  color: context.colors.textSecondary,
                  fontWeight: FontWeight.w500,
                ),
              ),
              const SizedBox(height: AppSpacing.ml),
              FilledButton.icon(
                onPressed: onTap,
                icon: const Icon(Icons.refresh_rounded),
                label: const Text(AppStrings.buttonTryAgain),
              ),
              if (secondary != null) ...[
                const SizedBox(height: AppSpacing.sm),
                secondary!,
              ],
            ],
          ),
        ),
      ),
    );
  }
}
