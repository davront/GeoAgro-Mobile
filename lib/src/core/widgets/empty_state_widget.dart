import 'package:flutter/material.dart';
import 'package:agro_employee_public/design_system/tokens/adaptive_colors.dart';
import 'package:agro_employee_public/design_system/tokens/spacing.dart';
import 'package:agro_employee_public/localization/app_strings.dart';
import '../../../design_system/tokens/typography.dart';

/// Единое пустое состояние приложения (главная, задачи, фермеры,
/// уведомления, очередь, статистика): по центру иконка `textTertiary`,
/// заголовок и подсказка, что делать дальше.
class EmptyStateWidget extends StatelessWidget {
  final IconData icon;
  final String message;
  final String? subMessage;

  /// Кнопка выхода из пустого состояния (например, сбросить фильтр).
  final Widget? action;

  const EmptyStateWidget({
    super.key,
    this.icon = Icons.inbox_outlined,
    this.message = AppStrings.emptyStateNoData,
    this.subMessage,
    this.action,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 48, color: context.colors.textTertiary),
            const SizedBox(height: AppSpacing.md),
            Text(
              message,
              textAlign: TextAlign.center,
              style: AppTypography.headlineSmall(context)
                  .copyWith(color: context.colors.textSecondary),
            ),
            if (subMessage != null) ...[
              const SizedBox(height: AppSpacing.sm),
              Text(
                subMessage!,
                textAlign: TextAlign.center,
                style: AppTypography.secondary(context)
                    .copyWith(color: context.colors.textTertiary),
              ),
            ],
            if (action != null) ...[
              const SizedBox(height: AppSpacing.md),
              action!,
            ],
          ],
        ),
      ),
    );
  }
}
