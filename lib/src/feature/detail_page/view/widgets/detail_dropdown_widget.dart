import 'package:flutter/material.dart';

import 'package:agro_employee_public/design_system/tokens/adaptive_colors.dart';
import 'package:agro_employee_public/design_system/tokens/typography.dart';
import 'package:agro_employee_public/design_system/tokens/radii.dart';

import 'form_style.dart';

class DropdownWithLabel extends StatelessWidget {
  final String? label;
  final String? hint;
  final Map<int, String> items;
  final int? selectedValue;
  final void Function(int?) onChanged;
  final bool hasError;
  final String? errorText;

  /// «*» у подписи, TalkBack: «…, majburiy».
  final bool required;

  const DropdownWithLabel({
    super.key,
    this.label,
    this.hint,
    required this.items,
    required this.selectedValue,
    required this.onChanged,
    this.hasError = false,
    this.errorText,
    this.required = false,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return MergeSemantics(
      child: Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (label != null) FormFieldLabel(label!, required: required),
            DropdownButtonFormField<int>(
              initialValue: selectedValue,
              isExpanded: true,
              style:
                  AppTypography.input(context).copyWith(color: c.textPrimary),
              icon: Icon(
                Icons.unfold_more_rounded,
                size: 20,
                color: c.textTertiary,
              ),
              decoration: formInputDecoration(
                context,
                hintText: hint ?? "Tanlang",
                hasError: hasError,
                errorText: errorText,
              ),
              dropdownColor: c.surfaceElevated,
              borderRadius: BorderRadius.circular(AppRadii.md),
              onChanged: onChanged,
              items: items.entries
                  .map(
                    (entry) => DropdownMenuItem<int>(
                      value: entry.key,
                      child: Text(
                        entry.value,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.bodyLarge(context)
                            .copyWith(color: c.textPrimary),
                      ),
                    ),
                  )
                  .toList(),
            ),
          ],
        ),
      ),
    );
  }
}
