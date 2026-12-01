import 'package:flutter/material.dart';
import 'package:agro_employee_public/design_system/tokens/adaptive_colors.dart';
import 'package:agro_employee_public/design_system/tokens/typography.dart';
import 'package:agro_employee_public/src/core/utils/uz_text.dart';

import 'form_style.dart';

/// Выбор из справочника (мева, нав, пайвандтаг): подпись сверху, поле во
/// всю ширину. Длинный список — с поиском по вводу.
class GenericDropWidget<T> extends StatelessWidget {
  final String labelText;
  final List<T> items;
  final T? selectedItem;
  final bool isLoading;
  final Function(T?) onChanged;
  final String Function(T) itemLabel;

  /// Не null — справочник не загрузился; [onRetry] даёт повторить.
  final String? errorText;
  final VoidCallback? onRetry;

  /// false — список недоступен (нечего выбирать), вместо подсказки
  /// [disabledHint].
  final bool enabled;
  final String? disabledHint;

  /// «*» у подписи — обязательное поле.
  final bool required;

  const GenericDropWidget({
    super.key,
    required this.labelText,
    required this.items,
    required this.selectedItem,
    required this.isLoading,
    required this.onChanged,
    required this.itemLabel,
    this.errorText,
    this.onRetry,
    this.enabled = true,
    this.disabledHint,
    this.required = false,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final searchable = items.length > 8;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          MergeSemantics(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                FormFieldLabel(labelText, required: required),
                // Ключ по выбору: DropdownMenu не очищает текст, когда
                // initialSelection сбрасывается в null (смена мевы).
                // Стрелка — IconButton 48 dp раздувал поле до 56; меньше
                // кнопка — поле той же высоты, что текстовые (нажатие — всё
                // поле, ≥48).
                Theme(
                  data: Theme.of(context).copyWith(
                    iconButtonTheme: IconButtonThemeData(
                      style: IconButton.styleFrom(
                        minimumSize: const Size.square(40),
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                    ),
                  ),
                  child: DropdownMenu<T>(
                    key: ValueKey(selectedItem),
                    initialSelection: selectedItem,
                    expandedInsets: EdgeInsets.zero,
                    enabled: enabled && !isLoading,
                    enableFilter: searchable,
                    // «Şaftoli» находит «Shaftoli» и наоборот.
                    filterCallback: searchable
                        ? (entries, filter) {
                            final q = uzSearchKey(filter);
                            return [
                              for (final e in entries)
                                if (uzSearchKey(e.label).contains(q)) e,
                            ];
                          }
                        : null,
                    requestFocusOnTap: searchable,
                    menuHeight: 320,
                    textStyle: AppTypography.input(context)
                        .copyWith(color: c.textPrimary),
                    trailingIcon: isLoading
                        ? SizedBox.square(
                            dimension: 20,
                            child: CircularProgressIndicator(
                                strokeWidth: 2, color: c.accent),
                          )
                        : Icon(Icons.unfold_more_rounded,
                            size: 20, color: c.iconSecondary),
                    decorationBuilder: (context, _) => formInputDecoration(
                      context,
                      hintText: !enabled && disabledHint != null
                          ? disabledHint
                          : searchable
                              ? "Qidiring yoki tanlang"
                              : "Tanlang",
                      errorText: errorText,
                    ),
                    dropdownMenuEntries: [
                      for (final item in items)
                        DropdownMenuEntry<T>(
                            value: item, label: itemLabel(item)),
                    ],
                    onSelected: onChanged,
                  ),
                ),
              ],
            ),
          ),
          if (errorText != null && onRetry != null)
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: onRetry,
                icon: const Icon(Icons.refresh_rounded, size: 20),
                label: const Text("Qayta uriniş"),
              ),
            ),
        ],
      ),
    );
  }
}
