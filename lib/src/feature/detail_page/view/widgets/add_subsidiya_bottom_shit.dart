import 'package:flutter/material.dart';
import 'package:agro_employee_public/src/core/utils/validation_utils.dart';
import 'form_style.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../../localization/app_strings.dart';
import '../../../../core/utils/thousands_separator_input_formatter.dart';
import '../../../../core/widgets/year_wheel_picker.dart';
import 'package:agro_employee_public/design_system/tokens/spacing.dart';

import '../../vm/detail_vm.dart';
import 'detail_dropdown_widget.dart';
import 'detail_text_fild_widget.dart';
import 'switch_card_widget.dart';

class AddSubsidiyaBottomShit extends ConsumerStatefulWidget {
  const AddSubsidiyaBottomShit({super.key});

  @override
  ConsumerState<AddSubsidiyaBottomShit> createState() =>
      _AddSubsidiyaBottomShitState();
}

class _AddSubsidiyaBottomShitState
    extends ConsumerState<AddSubsidiyaBottomShit> {
  // Поле `sub_*` с ошибкой → прокрутка к нему (revealSheetError).
  final Map<String, GlobalKey> _keys = {};
  GlobalKey _k(String field) => _keys.putIfAbsent(field, GlobalKey.new);

  @override
  Widget build(BuildContext context) {
    final detailVm = ref.watch(detailVM);
    final isEfficiency = ref.watch(detailVm.switchEfficiency);

    return Padding(
      padding: EdgeInsets.only(
        left: AppSpacing.screenPadding,
        right: AppSpacing.screenPadding,
        bottom: MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Flexible(
            child: SingleChildScrollView(
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  const SheetHeader("Subsidiya qöşiş va töldiriş"),
                  // Год — выбор колёсиком
                  YearWheelPicker(
                    key: _k('sub_year'),
                    label: "Subsidiya ajratilgan yil",
                    required: true,
                    hint: "Yilni tanlang",
                    selectedYear: detailVm.selectedDate3?.year,
                    onYearSelected: (year) {
                      detailVm.setSelectedDate3(DateTime(year));
                    },
                    errorText: detailVm.errorFor('sub_year'),
                  ),
                  CustomTextFieldWithLabel(
                    key: _k('sub_contract'),
                    controller: detailVm.subsidiyaContract,
                    onTextChanged: (_) =>
                        detailVm.clearFieldError('sub_contract'),
                    hintText: "Raqamni kiriting",
                    label: "Subsidiya şartnoma raqami",
                    required: true,
                    errorText: detailVm.errorFor('sub_contract'),
                    maxLength: 50,
                    textCapitalization: TextCapitalization.characters,
                    inputFormatters: [
                      FilteringTextInputFormatter.allow(
                          ValidationUtils.nameCharsetFormatter)
                    ],
                  ),
                  CustomTextFieldWithLabel(
                    key: _k('sub_amount'),
                    controller: detailVm.subsidiyaAmount,
                    onTextChanged: (_) =>
                        detailVm.clearFieldError('sub_amount'),
                    hintText: "0",
                    keyboardType: TextInputType.number,
                    label: "Ajratilgan subsidiya miqdori",
                    required: true,
                    suffixText: "söm",
                    errorText: detailVm.errorFor('sub_amount'),
                    // 15 цифр + разделители: дальше double теряет точность.
                    maxLength: 19,
                    // Как у инвестиций: нецифры и копейки («1 234,50»)
                    // отбрасывает сам ThousandsSeparator.
                    inputFormatters: [ThousandsSeparatorInputFormatter()],
                  ),
                  DropdownWithLabel(
                    key: _k('sub_type'),
                    items: AppLocalizedMaps.subsidyTypes,
                    hint: "Tanlang",
                    selectedValue: detailVm.selectedSubsidyType,
                    errorText: detailVm.errorFor('sub_type'),
                    label: "Subsidiya ajratilgan yönaliş",
                    required: true,
                    onChanged: (value) {
                      detailVm.setSubsidyType(value);
                    },
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  CustomSwitchCard(
                    label: "Subsidiya samaradormi?",
                    switchValue: isEfficiency,
                    onChanged: (value) {
                      ref.read(detailVm.switchEfficiency.notifier).state =
                          value;
                    },
                  ),
                ],
              ),
            ),
          ),
          SheetActions(
            onCancel: () {
              detailVm.resetSubsidy(ref);
              Navigator.pop(context);
            },
            onConfirm: () {
              // Ошибка — под полем (errorFor('sub_*')), без диалога.
              final error = detailVm.validateSubsidySheet();
              if (error != null) {
                HapticFeedback.heavyImpact();
                revealSheetError(context, _keys[detailVm.erroredField],
                    formErrorSummary(detailVm.errorCount('sub_'), error));
                return;
              }
              HapticFeedback.lightImpact();
              detailVm.addSubsidiyaList(ref);
              Navigator.pop(context);
            },
          ),
        ],
      ),
    );
  }
}
