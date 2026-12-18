import 'package:flutter/material.dart';
import 'package:agro_employee_public/src/core/utils/validation_utils.dart';
import 'package:flutter/services.dart';

import 'package:agro_employee_public/design_system/tokens/colors.dart'
    as design_colors;
import 'package:agro_employee_public/design_system/tokens/adaptive_colors.dart';
import 'package:agro_employee_public/design_system/tokens/typography.dart';
import 'package:agro_employee_public/design_system/tokens/spacing.dart';
import 'package:agro_employee_public/localization/app_strings.dart';
import 'package:agro_employee_public/src/feature/detail_page/view/widgets/form_style.dart';

/// Запрос на удаление плантации: причина обязательна, решение за модератором.
class DeleteConfirmationDialog extends StatefulWidget {
  final ValueChanged<String> onConfirm;
  final VoidCallback onCancel;
  final bool isDeleting;

  const DeleteConfirmationDialog({
    super.key,
    required this.onConfirm,
    required this.onCancel,
    this.isDeleting = false,
  });

  @override
  State<DeleteConfirmationDialog> createState() =>
      _DeleteConfirmationDialogState();
}

class _DeleteConfirmationDialogState extends State<DeleteConfirmationDialog> {
  final TextEditingController _reasonController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _reasonController.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _reasonController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final hasReason = _reasonController.text.trim().isNotEmpty;

    return AlertDialog(
      title: const Text("Plantatsiyani öçiriş"),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              "Sörov moderatorga yuboriladi. U tasdiqlagaç, plantatsiya öçiriladi.",
              style: AppTypography.secondary(context)
                  .copyWith(color: c.textSecondary),
            ),
            const SizedBox(height: AppSpacing.md),
            // Подпись над полем и подсказка под ним — как в формах; поле
            // без плавающего label, его рамку ничто не разрезает.
            // Видимая подпись — отдельным Text; TalkBack называет поле
            // через Semantics, иначе прозвучит безымянное «поле ввода».
            const ExcludeSemantics(child: FormFieldLabel("Öçiriş sababi")),
            Semantics(
              label: "Öçiriş sababi",
              child: TextField(
                controller: _reasonController,
                maxLines: 3,
                minLines: 2,
                autofocus: true,
                maxLength: 500,
                inputFormatters: [
                  FilteringTextInputFormatter.allow(
                      ValidationUtils.commentCharsetFormatter),
                ],
                textCapitalization: TextCapitalization.sentences,
                style:
                    AppTypography.input(context).copyWith(color: c.textPrimary),
                decoration: InputDecoration(
                  fillColor: c.dialogFieldFill,
                  // Лимит — защита API от «простыни», счётчик не нужен.
                  counterText: '',
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.xs),
            Text(
              "Sababni yozmasangiz, sörov yuborilmaydi",
              style: AppTypography.bodySmall(context)
                  .copyWith(color: c.textSecondary),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: widget.isDeleting ? null : widget.onCancel,
          child: const Text(AppStrings.buttonCancel),
        ),
        FilledButton(
          onPressed: widget.isDeleting || !hasReason
              ? null
              : () => widget.onConfirm(_reasonController.text.trim()),
          // Белый текст на error #DC2626 — 4.8:1 в обеих темах.
          // Неактивная — нейтральная, как выключенные кнопки M3: бледно-
          // красная с белым текстом не читалась, а в dark казалась активной.
          style: FilledButton.styleFrom(
            backgroundColor: design_colors.AppColors.error,
            foregroundColor: Colors.white,
            disabledBackgroundColor: c.segmentTrack,
            disabledForegroundColor: c.textPrimary.withValues(alpha: 0.38),
          ),
          child: widget.isDeleting
              ? SizedBox.square(
                  dimension: 20,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: c.textSecondary,
                  ),
                )
              : const Text(AppStrings.buttonDelete),
        ),
      ],
    );
  }
}
