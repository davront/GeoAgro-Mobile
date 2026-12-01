import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:agro_employee_public/design_system/components/field_error.dart';

import 'package:agro_employee_public/design_system/tokens/spacing.dart';
import 'package:agro_employee_public/localization/app_strings.dart';
import 'package:agro_employee_public/design_system/tokens/typography.dart';
import 'package:agro_employee_public/design_system/tokens/radii.dart';
import 'package:agro_employee_public/design_system/tokens/adaptive_colors.dart';

class YearWheelPicker extends StatelessWidget {
  final int? selectedYear;
  final ValueChanged<int> onYearSelected;
  final String label;
  final String hint;
  final int startYear;
  final int? endYear;

  /// Ошибка проверки: красная рамка и подпись под полем, как у DateFieldBox.
  final String? errorText;

  /// «*» у подписи; TalkBack читает «…, majburiy».
  final bool required;

  const YearWheelPicker({
    super.key,
    this.selectedYear,
    required this.onYearSelected,
    this.label = AppStrings.yearLabel,
    this.hint = AppStrings.yearHint,
    this.startYear = 2000,
    this.endYear,
    this.errorText,
    this.required = false,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final error = errorText;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Подпись читает сама кнопка ниже — здесь только визуально.
        ExcludeSemantics(
          child: Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.sm),
            // Как FormFieldLabel у остальных полей формы.
            child: Text.rich(
              TextSpan(text: label, children: [
                if (required)
                  TextSpan(text: ' *', style: TextStyle(color: c.error)),
              ]),
              style: AppTypography.secondary(context).copyWith(
                fontWeight: FontWeight.w500,
                color: c.textSecondary,
              ),
            ),
          ),
        ),
        Semantics(
          button: true,
          label: required ? '$label, ${AppStrings.requiredSuffix}' : label,
          value: selectedYear?.toString() ?? hint,
          // Ошибка читается вместе с полем, как у TextField.
          hint: error,
          excludeSemantics: true,
          // excludeSemantics срезает tap у InkWell — отдаём его здесь.
          onTap: () => _showYearPicker(context),
          child: Material(
            color: c.fieldFill,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(AppRadii.input),
              side: error != null
                  ? BorderSide(color: c.error, width: 1.5)
                  : BorderSide.none,
            ),
            child: InkWell(
              onTap: () => _showYearPicker(context),
              borderRadius: BorderRadius.circular(AppRadii.input),
              child: ConstrainedBox(
                constraints: const BoxConstraints(
                    minHeight: AppSpacing.minTouchTarget,
                    minWidth: double.infinity),
                child: Padding(
                  // 20 = отступ текста в TextField/выпадающих списках формы
                  // (contentPadding 16 + зазор OutlineInputBorder 4).
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.ml,
                    vertical: AppSpacing.inputPaddingVertical,
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        selectedYear != null ? selectedYear.toString() : hint,
                        style: AppTypography.input(context).copyWith(
                          color: selectedYear != null
                              ? c.textPrimary
                              : c.textTertiary,
                        ),
                      ),
                      Icon(
                        Icons.calendar_today_outlined,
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
        if (error != null)
          ExcludeSemantics(
            child: Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(error, style: fieldErrorStyle(context)),
            ),
          ),
        const SizedBox(height: AppSpacing.ms),
      ],
    );
  }

  void _showYearPicker(BuildContext context) {
    final currentYear = endYear ?? DateTime.now().year;
    final years = List.generate(
      currentYear - startYear + 1,
      (index) => startYear + index,
    );

    // Определяем начальный индекс
    int initialIndex = selectedYear != null
        ? years.indexOf(selectedYear!)
        : years.length - 1; // По умолчанию — текущий год
    if (initialIndex < 0) initialIndex = years.length - 1;

    // Год вне диапазона: колесо стоит на последнем — его и вернём.
    int tempSelectedYear = years[initialIndex];

    final scrollController = FixedExtentScrollController(
      initialItem: initialIndex,
    );

    showModalBottomSheet(
      context: context,
      backgroundColor: context.colors.surfaceVariant,
      shape: RoundedRectangleBorder(
        borderRadius:
            BorderRadius.vertical(top: Radius.circular(AppRadii.modal)),
      ),
      builder: (ctx) {
        return SafeArea(
          child: SizedBox(
            height: 300,
            child: Column(
              children: [
                // Заголовок с кнопками
                Padding(
                  padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.sm, vertical: AppSpacing.xs),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      // Отмена — обычная кнопка, не красная: это не удаление.
                      TextButton(
                        onPressed: () => Navigator.pop(ctx),
                        child: const Text(AppStrings.buttonCancel),
                      ),
                      Flexible(
                        child: Text(
                          hint,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTypography.headlineSmall(context)
                              .copyWith(color: context.colors.textPrimary),
                        ),
                      ),
                      TextButton(
                        onPressed: () {
                          onYearSelected(tempSelectedYear);
                          Navigator.pop(ctx);
                        },
                        child: const Text(
                          AppStrings.buttonSelect,
                          style: TextStyle(fontWeight: FontWeight.w600),
                        ),
                      ),
                    ],
                  ),
                ),
                Divider(
                  height: 1,
                  color: context.colors.cardDivider,
                ),
                // Колёсико
                Expanded(
                  child: CupertinoPicker(
                    scrollController: scrollController,
                    itemExtent: 48, // зона нажатия 48 dp
                    magnification: 1.2,
                    squeeze: 1.0,
                    useMagnifier: true,
                    selectionOverlay: Container(
                      decoration: BoxDecoration(
                        border: Border.symmetric(
                          horizontal: BorderSide(
                            color: context.colors.accent.withValues(alpha: 0.3),
                            width: 1,
                          ),
                        ),
                      ),
                    ),
                    onSelectedItemChanged: (index) {
                      tempSelectedYear = years[index];
                    },
                    children: years
                        .map(
                          (year) => Center(
                            child: Text(
                              year.toString(),
                              style: AppTypography.title(context).copyWith(
                                fontWeight: FontWeight.w400,
                                color: context.colors.textPrimary,
                              ),
                            ),
                          ),
                        )
                        .toList(),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    ).whenComplete(() => scrollController.dispose());
  }
}
