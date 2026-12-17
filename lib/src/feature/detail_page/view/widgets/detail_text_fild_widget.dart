import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'package:agro_employee_public/design_system/tokens/adaptive_colors.dart';
import 'package:agro_employee_public/design_system/tokens/typography.dart';
import 'package:agro_employee_public/localization/app_strings.dart';

import 'form_style.dart';

class CustomTextFieldWithLabel extends StatelessWidget {
  final String? label;
  final TextEditingController controller;
  final ValueChanged<String> onTextChanged;
  final String hintText;
  final TextInputType? keyboardType;
  final List<TextInputFormatter>? inputFormatters;
  final String? suffixText;
  final bool hasError;
  final String? errorText;
  final int? maxLength;
  final TextInputAction textInputAction;
  final ValueChanged<String>? onSubmitted;
  final VoidCallback? onEditingComplete;
  final TextCapitalization textCapitalization;

  /// «*» у подписи, TalkBack: «…, majburiy».
  final bool required;

  /// Значение задано рисунком на карте (GA-32): правится только через него.
  final bool readOnly;

  const CustomTextFieldWithLabel({
    super.key,
    this.label,
    required this.controller,
    required this.onTextChanged,
    required this.hintText,
    this.keyboardType,
    this.inputFormatters,
    this.suffixText,
    this.hasError = false,
    this.errorText,
    this.maxLength,
    this.textInputAction = TextInputAction.next,
    this.onSubmitted,
    this.onEditingComplete,
    this.textCapitalization = TextCapitalization.none,
    this.required = false,
    this.readOnly = false,
  });

  @override
  Widget build(BuildContext context) {
    // MergeSemantics: TalkBack читает подпись вместе с полем.
    return MergeSemantics(
      child: Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (label != null)
              Semantics(
                label: suffixText == null
                    ? null
                    : [
                        label,
                        suffixText,
                        if (required) AppStrings.requiredSuffix
                      ].join(', '),
                excludeSemantics: suffixText != null,
                child: FormFieldLabel(label!, required: required),
              ),
            TextField(
              controller: controller,
              readOnly: readOnly,
              keyboardType: keyboardType,
              inputFormatters: inputFormatters,
              maxLength: maxLength,
              textInputAction: textInputAction,
              textCapitalization: textCapitalization,
              onSubmitted: onSubmitted,
              onEditingComplete: onEditingComplete,
              style: AppTypography.input(context).copyWith(
                color: context.colors.textPrimary,
              ),
              decoration: formInputDecoration(
                context,
                hintText: hintText,
                hasError: hasError,
                errorText: errorText,
                suffixText: suffixText,
                hideCounter: maxLength != null,
              ),
              onChanged: onTextChanged,
            ),
          ],
        ),
      ),
    );
  }
}
