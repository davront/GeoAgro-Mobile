import 'package:flutter/material.dart';

import 'package:agro_employee_public/design_system/tokens/adaptive_colors.dart';
import 'package:agro_employee_public/design_system/tokens/typography.dart';

/// Вид ошибки поля во всех формах: caption цвета error. Поле с ошибкой —
/// рамка error 1.5 (см. formInputDecoration).
TextStyle fieldErrorStyle(BuildContext context) =>
    AppTypography.caption(context).copyWith(color: context.colors.error);

/// Текст ошибки под полем или блоком — с того же левого края, что подпись
/// поля. [indent] — если подпись сама с отступом (заголовок группы над
/// карточкой, строка внутри карточки без полей).
class FormErrorText extends StatelessWidget {
  final String? text;
  final double indent;
  const FormErrorText(this.text, {super.key, this.indent = 0});

  @override
  Widget build(BuildContext context) {
    final t = text;
    if (t == null) return const SizedBox.shrink();
    return Padding(
      padding: EdgeInsets.only(top: 4, bottom: 8, left: indent),
      child: Text(t, style: fieldErrorStyle(context)),
    );
  }
}
