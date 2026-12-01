import 'package:flutter/material.dart';

import 'package:agro_employee_public/design_system/tokens/adaptive_colors.dart';
import '../../../../../localization/app_strings.dart';

/// Подтверждение необратимого действия формы (удалить, выйти без
/// сохранения). Стиль — из dialogTheme. true — пользователь подтвердил.
Future<bool> confirmEditAction(
  BuildContext context, {
  required String title,
  required String message,
  String confirmLabel = AppStrings.buttonDelete,
  String cancelLabel = AppStrings.buttonCancel,
}) async {
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(title),
      content: Text(message),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: Text(cancelLabel),
        ),
        TextButton(
          onPressed: () => Navigator.pop(context, true),
          style:
              TextButton.styleFrom(foregroundColor: context.colors.destructive),
          child: Text(confirmLabel),
        ),
      ],
    ),
  );
  return confirmed == true;
}
