import 'package:flutter/material.dart';
import 'package:agro_employee_public/design_system/components/field_error.dart';
import 'package:agro_employee_public/design_system/tokens/adaptive_colors.dart';
import '../../../design_system/tokens/spacing.dart';
import '../../../design_system/tokens/typography.dart';
import '../../../localization/app_strings.dart';

/// Строка "выбрать PDF" + статус уже выбранного/загруженного файла, для
/// deal_file/resolution_file. fileUrl — ссылка с сервера или локальный
/// путь только что выбранного файла: и create, и edit отправляют файл
/// после сохранения формы.
class DocFileRow extends StatelessWidget {
  final String label;
  final String? fileUrl;
  final bool isUploading;
  final VoidCallback onTap;

  /// Не null — у выбранного файла появляется кнопка «×».
  final VoidCallback? onClear;
  final String? errorText;

  const DocFileRow({
    super.key,
    required this.label,
    required this.fileUrl,
    required this.isUploading,
    required this.onTap,
    this.onClear,
    this.errorText,
  });

  /// Имя файла из локального пути или URL.
  static String _fileName(String path) {
    final last = path.split(RegExp(r'[/\\]')).lastWhere(
          (s) => s.isNotEmpty,
          orElse: () => path,
        );
    final name = last.split('?').first;
    try {
      return Uri.decodeComponent(name);
    } on ArgumentError {
      return name; // «%» в локальном имени файла
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final selected = fileUrl != null;
    final action = selected ? AppStrings.fileReplace : AppStrings.fileUpload;
    return Padding(
      // Шаг формы, как у полей (12).
      padding: const EdgeInsets.only(bottom: AppSpacing.ms),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              // Выбранный файл — зелёная галочка, а не зелёный текст (контраст).
              Icon(
                selected
                    ? Icons.check_circle_rounded
                    : Icons.description_outlined,
                size: 20,
                color: selected ? c.accent : c.iconSecondary,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      label,
                      style: AppTypography.secondary(context)
                          .copyWith(color: c.textPrimary),
                    ),
                    if (selected)
                      Text(
                        _fileName(fileUrl!),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.caption(context)
                            .copyWith(color: c.textTertiary),
                      ),
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              if (isUploading)
                SizedBox.square(
                  dimension: AppSpacing.minTouchTarget,
                  child: Center(
                    child: SizedBox.square(
                      dimension: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: c.accent,
                      ),
                    ),
                  ),
                )
              else ...[
                TextButton(
                  onPressed: onTap,
                  // На форме две такие строки: TalkBack называет файл,
                  // а не два одинаковых «Yuklaş».
                  child: Text(
                    action,
                    semanticsLabel: '$label: $action',
                  ),
                ),
                if (selected && onClear != null)
                  IconButton(
                    tooltip: '$label: ${AppStrings.fileRemove}',
                    onPressed: onClear,
                    icon: Icon(Icons.close_rounded,
                        size: 20, color: c.iconSecondary),
                  ),
              ],
            ],
          ),
          if (errorText != null)
            Padding(
              padding: const EdgeInsets.only(left: 30, top: 2),
              child: Text(
                errorText!,
                style: fieldErrorStyle(context),
              ),
            ),
        ],
      ),
    );
  }
}
