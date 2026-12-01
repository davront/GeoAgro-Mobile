import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:agro_employee_public/design_system/tokens/adaptive_colors.dart';
import 'package:agro_employee_public/design_system/tokens/radii.dart';
import 'package:agro_employee_public/design_system/tokens/spacing.dart';
import 'package:agro_employee_public/design_system/tokens/typography.dart';

import 'form_style.dart';

class CreatedTime extends StatelessWidget {
  final DateTime? selectedDate;
  final void Function(DateTime) setSelectedDate;

  /// Не null — у выбранной даты появляется кнопка «×» для очистки.
  final VoidCallback? onClear;
  final String? semanticLabel;
  final String? errorText;

  const CreatedTime({
    super.key,
    required this.selectedDate,
    required this.setSelectedDate,
    this.onClear,
    this.semanticLabel,
    this.errorText,
  });

  @override
  Widget build(BuildContext context) {
    return DateFieldBox(
      date: selectedDate,
      onClear: onClear,
      semanticLabel: semanticLabel,
      errorText: errorText,
      onTap: () async {
        final today = DateTime.now();
        final initialDate = selectedDate ?? today;
        final lastDate = today; // Ограничиваем до сегодняшнего дня
        final adjustedInitialDate =
            initialDate.isAfter(lastDate) ? lastDate : initialDate;
        final pickedDate = await showDatePicker(
          context: context,
          initialDate: adjustedInitialDate,
          firstDate: DateTime(1900),
          lastDate: lastDate,
        );
        if (pickedDate != null) {
          setSelectedDate(pickedDate);
        }
      },
    );
  }
}

/// Поле даты в стиле формы: заливка без рамки, дата табличными цифрами.
/// Используется и в edit-форме.
class DateFieldBox extends StatelessWidget {
  final DateTime? date;
  final VoidCallback onTap;
  final VoidCallback? onClear;
  final String? semanticLabel;
  final String? errorText;

  const DateFieldBox({
    super.key,
    required this.date,
    required this.onTap,
    this.onClear,
    this.semanticLabel,
    this.errorText,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final hasError = errorText != null;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Material(
            color: formFieldFill(context),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(AppRadii.input),
              side: hasError
                  ? BorderSide(color: c.error, width: 1.5)
                  : BorderSide.none,
            ),
            child: Row(
              children: [
                Expanded(
                  child: Semantics(
                    button: true,
                    label: semanticLabel,
                    child: InkWell(
                      borderRadius: BorderRadius.circular(AppRadii.input),
                      onTap: onTap,
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(
                            minHeight: AppSpacing.minTouchTarget),
                        child: Padding(
                          // 20 — как текст в полях и списках формы.
                          padding: const EdgeInsets.symmetric(
                              horizontal: AppSpacing.ml, vertical: 12),
                          child: Row(
                            children: [
                              Expanded(
                                child: Text(
                                  date != null
                                      ? DateFormat('dd.MM.yyyy').format(date!)
                                      : "Sanani tanlang",
                                  style:
                                      AppTypography.bodyLarge(context).copyWith(
                                    color: date != null
                                        ? c.textPrimary
                                        : c.textTertiary,
                                  ),
                                ),
                              ),
                              Icon(
                                Icons.calendar_today_rounded,
                                color: c.iconSecondary,
                                size: 20,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                if (date != null && onClear != null)
                  IconButton(
                    tooltip: "Sanani tozalaş",
                    onPressed: onClear,
                    icon: Icon(Icons.close_rounded,
                        size: 20, color: c.iconSecondary),
                  ),
              ],
            ),
          ),
          if (hasError)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(errorText!, style: fieldErrorStyle(context)),
            ),
        ],
      ),
    );
  }
}
