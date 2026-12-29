import 'package:agro_employee_public/src/feature/edit/vm/edit_vm.dart';
import 'package:agro_employee_public/src/core/utils/area_format.dart';
import 'package:flutter/material.dart';
import 'package:agro_employee_public/localization/app_strings.dart';
import 'package:agro_employee_public/design_system/tokens/adaptive_colors.dart';
import 'package:agro_employee_public/design_system/tokens/motion.dart';
import 'package:agro_employee_public/design_system/tokens/radii.dart';
import 'package:agro_employee_public/design_system/tokens/spacing.dart';
import 'package:agro_employee_public/design_system/tokens/typography.dart';
import '../../../detail_page/view/widgets/form_style.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import '../../../../core/setting/setup.dart';
import '../../../detail_page/view/widgets/created_time_widget.dart';
import '../../../detail_page/view/widgets/detail_text_fild_widget.dart';
import '../../../detail_page/view/widgets/generic_drop_widget.dart';
import '../../../detail_page/view/widgets/switch_card_widget.dart';
import '../../vm/edit_input_rules.dart';
import '../../../detail_page/vm/plantation_type_form.dart';
import '../../../detail_page/view/widgets/sub_area_draw_row.dart';
import '../../../google_map/sub_area_request.dart';

const _area = <TextInputFormatter>[EditDecimalFormatter()];
// Тонны — 2 знака после запятой, как в create.
const _tonna = <TextInputFormatter>[EditDecimalFormatter(maxDecimals: 2)];
const _schema = <TextInputFormatter>[
  EditDecimalFormatter(maxIntDigits: 3, maxDecimals: 2)
];

class EditFruitBottomShit extends ConsumerStatefulWidget {
  final EditVM viewModelm;

  const EditFruitBottomShit({super.key, required this.viewModelm});

  @override
  ConsumerState<EditFruitBottomShit> createState() =>
      _EditFruitBottomShitState();
}

class _EditFruitBottomShitState extends ConsumerState<EditFruitBottomShit> {
  /// Поле с ошибкой проверки и её текст — показываются под полем.
  (String, String)? _error;

  String? _errorFor(String field) => _error?.$1 == field ? _error!.$2 : null;

  void _clearError([Object? _]) {
    if (_error != null) setState(() => _error = null);
  }

  final _fieldKeys = <String, GlobalKey>{};
  GlobalKey _key(String field) => _fieldKeys.putIfAbsent(field, GlobalKey.new);

  /// Поле с ошибкой может быть за краем шторки (клавиатура, textScale).
  void _scrollToError(String field) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final ctx = _fieldKeys[field]?.currentContext;
      if (ctx == null || !mounted) return;
      Scrollable.ensureVisible(
        ctx,
        duration: AppMotion.of(context, AppMotion.normal),
        curve: AppMotion.easeOut,
        alignment: 0.2,
      );
    });
  }

  (String, String)? _validate(EditVM vm, bool isIqtisodiy) {
    double? num(TextEditingController c) =>
        double.tryParse(c.text.trim().replaceAll(',', '.'));

    if (vm.selectedFruit == null) return ('fruit', "Meva turini tanlang");
    if (vm.selectedFruitVariety == null) {
      return ('variety', "Meva navini tanlang");
    }
    if (isIqtisodiy) {
      final area = num(vm.economicInefficientAreaController);
      if (area == null || area < 0.1) {
        return ('economic_area', "Maydonni kiriting (kamida 0,1 ga)");
      }
      return null;
    }
    if (vm.selectedDate2 == null) return ('date', "Ekilgan sanani tanlang");
    final garden = vm.gardenYear;
    if (yearBeforeGarden(vm.selectedDate2!.year, garden)) {
      return (
        'date',
        "Ekilgan sana boğ barpo etilgan yildan ($garden) oldin bölişi mumkin emas"
      );
    }
    final area = num(vm.cultivatedArea);
    if (area == null || area < 0.1) {
      return ('area', "Maydonni kiriting (kamida 0,1 ga)");
    }
    if (vm.tonnaController.text.trim().isNotEmpty &&
        num(vm.tonnaController) == null) {
      return ('tonna', "Hosil miqdori notöğri");
    }
    if ((num(vm.sxema1) ?? 0) <= 0) return ('sxema1', "Qator orasini kiriting");
    if ((num(vm.sxema2) ?? 0) <= 0) return ('sxema2', "Tup orasini kiriting");
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final editVM = ref.watch(editVm);
    final fruits = fruitsForType(fruitList, editVM.selectedPlantationType);
    final isFenced = ref.watch(switchFenced);
    final isIqtisodiy = ref.watch(switchIqtisodiy);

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
          // Заголовок вне прокрутки: при докрутке к ошибке не уходит под ручку.
          const SheetHeader("Maydon haqida maʼlumotlar"),
          Flexible(
            child: SingleChildScrollView(
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  CustomSwitchCard(
                    inset: 0,
                    label: "Iqtisodiy samarasiz maydon",
                    subtitle: "Kam hosilli boğ (tok) maydoni",
                    switchValue: isIqtisodiy,
                    onChanged: (value) {
                      _clearError();
                      ref.read(switchIqtisodiy.notifier).state = value;
                      if (!value) {
                        // Выключаем экономически неэффективный режим - очищаем его поля
                        editVM.economicInefficientAreaController.clear();
                      } else {
                        // Включаем экономически неэффективный режим - очищаем поля обычной посадки
                        editVM.cultivatedArea.clear();
                        editVM.tonnaController.clear();
                        editVM.sxema1.clear();
                        editVM.sxema2.clear();
                        editVM.clearSelectedDate2();
                        editVM.selectedFruitRoot = null;
                        ref.read(switchFenced.notifier).state = false;
                      }
                    },
                    childWidgets: [
                      const SizedBox(height: AppSpacing.ms),
                      CustomTextFieldWithLabel(
                        key: _key('economic_area'),
                        controller: editVM.economicInefficientAreaController,
                        onTextChanged: (v) {
                          _clearError();
                          editVM.onAreaChanged(v);
                        },
                        hintText: "0",
                        label: "Iqtisodiy samarasiz maydon",
                        required: true,
                        suffixText: "ga",
                        errorText: _errorFor('economic_area'),
                        keyboardType: const TextInputType.numberWithOptions(
                            decimal: true),
                        inputFormatters: _area,
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.md),
                  GenericDropWidget(
                    key: _key('fruit'),
                    labelText: "Meva turi",
                    required: true,
                    items: fruits,
                    selectedItem: fruits.contains(editVM.selectedFruit)
                        ? editVM.selectedFruit
                        : null,
                    isLoading: editVM.isLoading2,
                    errorText: _errorFor('fruit') ?? editVM.fruitLoadError,
                    onRetry:
                        editVM.fruitLoadError == null ? null : editVM.getFruit,
                    onChanged: (value) {
                      _clearError();
                      editVM.setFruit(value);
                      editVM.selectedFruitVariety = null;
                      editVM.selectedFruitRoot = null;
                      if (value != null) editVM.loadFruitDetails(value);
                    },
                    itemLabel: (item) => item.name,
                  ),
                  GenericDropWidget(
                    key: _key('variety'),
                    labelText: "Meva navi",
                    required: true,
                    items: editVM.fruitVerityList,
                    selectedItem: editVM.selectedFruitVariety,
                    isLoading: editVM.isLoadingFruitDetails,
                    errorText: _errorFor('variety') ?? editVM.varietyLoadError,
                    onRetry: editVM.varietyLoadError == null ||
                            editVM.selectedFruit == null
                        ? null
                        : () => editVM.loadFruitDetails(editVM.selectedFruit!),
                    onChanged: (value) {
                      _clearError();
                      editVM.setFruitVariety(value);
                    },
                    itemLabel: (item) => item.name,
                  ),
                  if (!isIqtisodiy) ...[
                    GenericDropWidget(
                      labelText: AppStrings.fieldRootstockType,
                      items: editVM.fruitRootList,
                      selectedItem: editVM.selectedFruitRoot,
                      isLoading: editVM.isLoadingFruitDetails,
                      onChanged: editVM.setFruitRoot,
                      itemLabel: (item) => item.name,
                    ),
                    const FormFieldLabel("Ekilgan sana", required: true),
                    CreatedTime(
                      key: _key('date'),
                      selectedDate: editVM.selectedDate2,
                      setSelectedDate: (date) {
                        _clearError();
                        editVM.setSelectedDate2(date);
                      },
                      semanticLabel: "Ekilgan sana",
                      errorText: _errorFor('date'),
                    ),
                    CustomTextFieldWithLabel(
                      key: _key('area'),
                      controller: editVM.cultivatedArea,
                      onTextChanged: (v) {
                        _clearError();
                        editVM.onAreaChanged(v);
                      },
                      hintText: "Masalan: 0,5",
                      label: "Ekilgan yer maydoni",
                      required: true,
                      suffixText: "ga",
                      // Ошибки рисования (сумма, контур) — из VM.
                      errorText:
                          _errorFor('area') ?? editVM.errorFor('sheet_area'),
                      readOnly: editVM.hasSubArea(SubAreaKind.fruit),
                      keyboardType:
                          const TextInputType.numberWithOptions(decimal: true),
                      inputFormatters: _area,
                    ),
                    SubAreaDrawRow(form: editVM, kind: SubAreaKind.fruit),
                    CustomTextFieldWithLabel(
                      key: _key('tonna'),
                      label: "Kutilayotgan hosil miqdori",
                      controller: editVM.tonnaController,
                      onTextChanged: _clearError,
                      hintText: "0",
                      suffixText: "t",
                      errorText: _errorFor('tonna'),
                      keyboardType:
                          const TextInputType.numberWithOptions(decimal: true),
                      inputFormatters: _tonna,
                    ),
                    const FormFieldLabel("Ekilgan köçat sxemasi, m",
                        required: true),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: CustomTextFieldWithLabel(
                            key: _key('sxema1'),
                            controller: editVM.sxema1,
                            onTextChanged: _clearError,
                            label: "Qator orasi",
                            hintText: "0",
                            errorText: _errorFor('sxema1'),
                            keyboardType: const TextInputType.numberWithOptions(
                                decimal: true),
                            inputFormatters: _schema,
                          ),
                        ),
                        const SizedBox(width: AppSpacing.sm),
                        // «×» на уровне полей: пустая подпись той же высоты.
                        ExcludeSemantics(
                          child: Column(
                            children: [
                              const Opacity(
                                  opacity: 0, child: FormFieldLabel(" ")),
                              Padding(
                                padding:
                                    const EdgeInsets.only(top: AppSpacing.ms),
                                child: Text("×",
                                    style: AppTypography.bodyLarge(context)
                                        .copyWith(
                                            color:
                                                context.colors.textTertiary)),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: AppSpacing.sm),
                        Expanded(
                          child: CustomTextFieldWithLabel(
                            key: _key('sxema2'),
                            controller: editVM.sxema2,
                            onTextChanged: _clearError,
                            label: "Tup orasi",
                            hintText: "0",
                            errorText: _errorFor('sxema2'),
                            textInputAction: TextInputAction.done,
                            keyboardType: const TextInputType.numberWithOptions(
                                decimal: true),
                            inputFormatters: _schema,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    CustomSwitchCard(
                      inset: 0,
                      label: "Himoya tösiği bilan öralganmi?",
                      switchValue: isFenced,
                      onChanged: (value) {
                        ref.read(switchFenced.notifier).state = value;
                      },
                    ),
                  ],
                  const SizedBox(height: AppSpacing.md),
                  Container(
                    // 14: высота строки как у полей формы.
                    padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.md, vertical: 14),
                    decoration: BoxDecoration(
                      color: formFieldFill(context),
                      borderRadius: BorderRadius.circular(AppRadii.input),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            "Umumiy maydon",
                            style: AppTypography.bodyMedium(context).copyWith(
                              fontWeight: FontWeight.w500,
                              color: context.colors.textSecondary,
                            ),
                          ),
                        ),
                        TweenAnimationBuilder<double>(
                          tween: Tween(end: editVM.getTotalArea(ref)),
                          duration: AppMotion.of(context, AppMotion.normal),
                          curve: AppMotion.easeOut,
                          builder: (context, v, _) => Text(
                            formatHectares(v),
                            style:
                                AppTypography.headlineMedium(context).copyWith(
                              color: context.colors.textPrimary,
                              fontFeatures: const [
                                FontFeature.tabularFigures()
                              ],
                            ),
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
            confirmLabel: editVM.isEditingDetail ? "Saqlaş" : "Qöşiş",
            onCancel: () {
              editVM.resetFields(ref);
              Navigator.pop(context);
            },
            onConfirm: () => _submit(editVM),
          ),
        ],
      ),
    );
  }

  void _submit(EditVM editVM) {
    final error = _validate(editVM, ref.read(switchIqtisodiy));
    if (error != null) {
      HapticFeedback.heavyImpact();
      setState(() => _error = error);
      _scrollToError(error.$1);
      SemanticsService.sendAnnouncement(
          View.of(context), error.$2, Directionality.of(context));
      return;
    }
    HapticFeedback.lightImpact();
    editVM.addSelectedDetail(ref);
    Navigator.pop(context);
  }
}
