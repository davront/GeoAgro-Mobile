import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'package:agro_employee_public/design_system/tokens/adaptive_colors.dart';
import 'package:agro_employee_public/design_system/tokens/radii.dart';
import 'package:agro_employee_public/design_system/tokens/spacing.dart';
import 'package:agro_employee_public/design_system/tokens/typography.dart';
import 'package:agro_employee_public/localization/app_strings.dart';

/// Постоянное поле поиска над списком. Запрос уходит через [debounceDuration]
/// после последнего ввода; крестик очищает поле и сразу сбрасывает поиск.
class SearchBarWidget extends StatefulWidget {
  final ValueChanged<String> onSearchChanged;
  final int debounceDuration;
  final String placeholder;

  const SearchBarWidget({
    super.key,
    required this.onSearchChanged,
    this.debounceDuration = 500,
    this.placeholder = AppStrings.searchHint,
  });

  @override
  State<SearchBarWidget> createState() => _SearchBarWidgetState();
}

class _SearchBarWidgetState extends State<SearchBarWidget> {
  final _controller = TextEditingController();
  Timer? _debounce;

  void _onChanged(String text) {
    setState(() {}); // показать/скрыть кнопку очистки
    _debounce?.cancel();
    _debounce = Timer(Duration(milliseconds: widget.debounceDuration),
        () => widget.onSearchChanged(_controller.text.trim()));
  }

  void _clear() {
    _controller.clear();
    _debounce?.cancel();
    setState(() {});
    widget.onSearchChanged('');
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    const border = OutlineInputBorder(
      borderRadius: BorderRadius.all(Radius.circular(AppRadii.full)),
      borderSide: BorderSide.none,
    );
    return Padding(
      padding: const EdgeInsets.fromLTRB(
          AppSpacing.screenPadding, AppSpacing.xs, AppSpacing.screenPadding,
          AppSpacing.sm),
      child: TextField(
        controller: _controller,
        onChanged: _onChanged,
        inputFormatters: [LengthLimitingTextInputFormatter(100)],
        textInputAction: TextInputAction.search,
        style: AppTypography.input(context).copyWith(color: c.textPrimary),
        cursorColor: c.accent,
        decoration: InputDecoration(
          hintText: widget.placeholder,
          hintStyle:
              AppTypography.input(context).copyWith(color: c.textTertiary),
          prefixIcon:
              Icon(Icons.search_rounded, size: 22, color: c.textTertiary),
          suffixIcon: _controller.text.isEmpty
              ? null
              : IconButton(
                  tooltip: AppStrings.searchClear,
                  icon: Icon(Icons.cancel_rounded,
                      size: 20, color: c.textTertiary),
                  onPressed: _clear,
                ),
          filled: true,
          // Поле лежит на фоне экрана: fieldFill с ним сливается.
          fillColor: c.surfaceVariant,
          constraints: const BoxConstraints(minHeight: 48),
          contentPadding: const EdgeInsets.symmetric(vertical: AppSpacing.ms),
          border: border,
          enabledBorder: border,
          focusedBorder: border,
        ),
      ),
    );
  }
}
