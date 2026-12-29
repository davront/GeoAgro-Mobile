import 'package:agro_employee_public/src/core/utils/area_format.dart';
import 'package:flutter/material.dart';
import 'package:agro_employee_public/localization/app_strings.dart';
import 'package:agro_employee_public/design_system/tokens/adaptive_colors.dart';
import 'package:agro_employee_public/design_system/tokens/radii.dart';
import 'package:agro_employee_public/design_system/tokens/spacing.dart';
import 'package:agro_employee_public/design_system/tokens/typography.dart';
import 'form_style.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter/services.dart';
import '../../vm/detail_vm.dart';
import 'generic_drop_widget.dart';
import 'created_time_widget.dart';
import 'detail_text_fild_widget.dart';
import 'sub_area_draw_row.dart';
import '../../../google_map/sub_area_request.dart';
import '../../vm/plantation_type_form.dart';
import 'switch_card_widget.dart';

final _area = decimalFormatter();
final _tonna = decimalFormatter(decimals: 2);
// Шаг посадки в метрах: «4», «2,5».
final _sxema = decimalFormatter(digits: 3, decimals: 2);

class FruitBottomShitWidget extends ConsumerStatefulWidget {
  const FruitBottomShitWidget({super.key});

  @override
  ConsumerState<FruitBottomShitWidget> createState() =>
      _FruitBottomShitWidgetState();
}

class _FruitBottomShitWidgetState extends ConsumerState<FruitBottomShitWidget> {
  // Поле `sheet_*` с ошибкой → прокрутка к нему (revealSheetError).
  final Map<String, GlobalKey> _keys = {};
  GlobalKey _k(String field) => _keys.putIfAbsent(field, GlobalKey.new);

  @override
  Widget build(BuildContext context) {
    final detailVm = ref.watch(detailVM);
    final fruits =
        fruitsForType(detailVm.fruitList, detailVm.selectedPlantationType);
    final switchFenced = ref.watch(detailVm.switchFenced);
    final switchIqtisodiy = ref.watch(detailVm.switchIqtisodiy);

    return Padding(
      // viewInsets — в dp, без .r: иначе под клавиатурой лишний зазор.
      padding: EdgeInsets.only(
        left: AppSpacing.screenPadding,
        right: AppSpacing.screenPadding,
        bottom: MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Заголовок вне прокрутки: при докрутке к ошибке не уходит под ручку.
          const SheetHeader("Maydon haqida maʼlumotlar"),
          Flexible(
            child: SingleChildScrollView(
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  CustomSwitchCard(
                    inset: 0,
                    label: "Iqtisodiy samarasiz maydon",
                    subtitle: "Kam hosilli boğ (tok) maydoni",
                    switchValue: switchIqtisodiy,
                    onChanged: (value) {
                      ref.read(detailVm.switchIqtisodiy.notifier).state = value;
                      detailVm.clearFieldError('sheet_econ');
                      detailVm.clearFieldError('sheet_area');
                      if (!value) {
                        // Выключаем экономически неэффективный режим - очищаем его поля
                        detailVm.economicInefficientAreaController.clear();
                      } else {
                        // Включаем экономически неэффективный режим - очищаем поля обычной посадки
                        detailVm.cultivatedArea.clear();
                        detailVm.tonnaController.clear();
                        detailVm.sxema1.clear();
                        detailVm.sxema2.clear();
                        detailVm.clearSelectedDate2();
                        detailVm.selectedFruitRoot = null;
                        ref.read(detailVm.switchFenced.notifier).state = false;
                      }
                    },
                    childWidgets: [
                      const SizedBox(height: 10),
                      CustomTextFieldWithLabel(
                        key: _k('sheet_econ'),
                        controller: detailVm.economicInefficientAreaController,
                        onTextChanged: (_) =>
                            detailVm.onSheetAreaChanged('sheet_econ'),
                        hintText: "0",
                        label: "Iqtisodiy samarasiz maydon",
                        required: true,
                        suffixText: "ga",
                        errorText: detailVm.errorFor('sheet_econ'),
                        keyboardType: const TextInputType.numberWithOptions(
                            decimal: true),
                        inputFormatters: [_area],
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.md),
                  GenericDropWidget(
                    key: _k('sheet_fruit'),
                    labelText: "Meva turi",
                    required: true,
                    items: fruits,
                    selectedItem: fruits.contains(detailVm.selectedFruit)
                        ? detailVm.selectedFruit
                        : null,
                    isLoading: detailVm.isLoading,
                    errorText: detailVm.fruitLoadError ??
                        detailVm.errorFor('sheet_fruit'),
                    onRetry: detailVm.fruitLoadError == null
                        ? null
                        : detailVm.getFruit,
                    onChanged: (value) {
                      detailVm.setFruit(value);
                      detailVm.selectedFruitVariety = null;
                      detailVm.selectedFruitRoot = null;
                      if (value != null) detailVm.loadFruitDetails(value);
                    },
                    itemLabel: (item) => item.name,
                  ),
                  GenericDropWidget(
                    key: _k('sheet_variety'),
                    labelText: "Meva navi",
                    required: true,
                    items: detailVm.fruitVerityList,
                    selectedItem: detailVm.fruitVerityList
                            .contains(detailVm.selectedFruitVariety)
                        ? detailVm.selectedFruitVariety
                        : null,
                    isLoading: detailVm.isLoading2,
                    enabled: detailVm.selectedFruit != null,
                    disabledHint: "Avval meva turini tanlang",
                    errorText: detailVm.varietyLoadError ??
                        detailVm.errorFor('sheet_variety'),
                    onRetry: detailVm.selectedFruit == null ||
                            detailVm.varietyLoadError == null
                        ? null
                        : () =>
                            detailVm.loadFruitDetails(detailVm.selectedFruit!),
                    onChanged: detailVm.setFruitVariety,
                    itemLabel: (item) => item.name,
                  ),
                  if (!switchIqtisodiy) ...[
                    GenericDropWidget(
                      labelText: AppStrings.fieldRootstockType,
                      items: detailVm.fruitRootList,
                      selectedItem: detailVm.fruitRootList
                              .contains(detailVm.selectedFruitRoot)
                          ? detailVm.selectedFruitRoot
                          : null,
                      isLoading: detailVm.isLoading2,
                      enabled: detailVm.selectedFruit != null,
                      disabledHint: "Avval meva turini tanlang",
                      onChanged: detailVm.setFruitRoot,
                      itemLabel: (item) => item.name,
                    ),
                    const FormFieldLabel("Ekilgan sana", required: true),
                    CreatedTime(
                      key: _k('sheet_date'),
                      selectedDate: detailVm.selectedDate2,
                      setSelectedDate: detailVm.setSelectedDate2,
                      semanticLabel: "Ekilgan sana",
                      errorText: detailVm.errorFor('sheet_date'),
                    ),
                    CustomTextFieldWithLabel(
                      key: _k('sheet_area'),
                      controller: detailVm.cultivatedArea,
                      onTextChanged: (_) =>
                          detailVm.onSheetAreaChanged('sheet_area'),
                      hintText: "Masalan: 0,5",
                      label: "Ekilgan yer maydoni",
                      required: true,
                      suffixText: "ga",
                      errorText: detailVm.errorFor('sheet_area'),
                      readOnly: detailVm.hasSubArea(SubAreaKind.fruit),
                      keyboardType:
                          const TextInputType.numberWithOptions(decimal: true),
                      inputFormatters: [_area],
                    ),
                    SubAreaDrawRow(form: detailVm, kind: SubAreaKind.fruit),
                    CustomTextFieldWithLabel(
                      key: _k('sheet_tonna'),
                      label: "Kutilayotgan hosil miqdori",
                      controller: detailVm.tonnaController,
                      onTextChanged: (_) =>
                          detailVm.clearFieldError('sheet_tonna'),
                      hintText: "0",
                      suffixText: "t",
                      errorText: detailVm.errorFor('sheet_tonna'),
                      keyboardType:
                          const TextInputType.numberWithOptions(decimal: true),
                      inputFormatters: [_tonna],
                    ),
                    const FormFieldLabel("Ekilgan köçat sxemasi",
                        required: true),
                    // У каждого поля своя подпись: TalkBack читает
                    // «Qator orasi, m: 4», а не одно число.
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: CustomTextFieldWithLabel(
                            key: _k('sheet_sxema1'),
                            label: "Qator orasi",
                            controller: detailVm.sxema1,
                            onTextChanged: (_) =>
                                detailVm.clearFieldError('sheet_sxema1'),
                            hintText: "4",
                            suffixText: "m",
                            errorText: detailVm.errorFor('sheet_sxema1'),
                            keyboardType: const TextInputType.numberWithOptions(
                                decimal: true),
                            inputFormatters: [_sxema],
                          ),
                        ),
                        const SizedBox(width: AppSpacing.md),
                        Expanded(
                          child: CustomTextFieldWithLabel(
                            key: _k('sheet_sxema2'),
                            label: "Tup orasi",
                            controller: detailVm.sxema2,
                            onTextChanged: (_) =>
                                detailVm.clearFieldError('sheet_sxema2'),
                            hintText: "2",
                            suffixText: "m",
                            errorText: detailVm.errorFor('sheet_sxema2'),
                            textInputAction: TextInputAction.done,
                            keyboardType: const TextInputType.numberWithOptions(
                                decimal: true),
                            inputFormatters: [_sxema],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    CustomSwitchCard(
                      inset: 0,
                      label: "Himoya tösiği bilan öralganmi?",
                      switchValue: switchFenced,
                      onChanged: (value) {
                        ref.read(detailVm.switchFenced.notifier).state = value;
                      },
                    ),
                  ],
                  const SizedBox(height: AppSpacing.md),
                  Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 16, vertical: 14),
                    decoration: BoxDecoration(
                      color: formFieldFill(context),
                      borderRadius: BorderRadius.circular(AppRadii.input),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            "Umumiy maydon",
                            style: AppTypography.bodyLarge(context).copyWith(
                              fontWeight: FontWeight.w500,
                              color: context.colors.textSecondary,
                            ),
                          ),
                        ),
                        Text(
                          formatHectares(
                              detailVm.getTotalArea(ref, includePending: true)),
                          style: AppTypography.headlineMedium(context).copyWith(
                            color: context.colors.textPrimary,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                ],
              ),
            ),
          ),
          SheetActions(
            confirmLabel:
                detailVm.editingDetailIndex != null ? "Saqlaş" : "Qöşiş",
            onCancel: () {
              detailVm.resetFields(ref);
              Navigator.pop(context);
            },
            onConfirm: () {
              // Ошибка — под полем (errorFor('sheet_*')), без диалога.
              final error = detailVm
                  .validateFruitSheet(ref.read(detailVm.switchIqtisodiy));
              if (error != null) {
                HapticFeedback.heavyImpact();
                revealSheetError(context, _keys[detailVm.erroredField],
                    formErrorSummary(detailVm.errorCount('sheet_'), error));
                return;
              }
              HapticFeedback.lightImpact();
              detailVm.addSelectedDetail(ref);
              Navigator.pop(context);
            },
          ),
        ],
      ),
    );
  }
}
