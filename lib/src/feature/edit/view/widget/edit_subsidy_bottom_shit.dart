import 'package:agro_employee_public/src/feature/edit/vm/edit_vm.dart';
import 'package:flutter/material.dart';
import 'package:agro_employee_public/src/core/utils/validation_utils.dart';
import '../../../detail_page/view/widgets/form_style.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../../localization/app_strings.dart';
import '../../../../core/widgets/year_wheel_picker.dart';
import '../../../detail_page/view/widgets/detail_dropdown_widget.dart';
import '../../../detail_page/view/widgets/detail_text_fild_widget.dart';
import '../../../detail_page/view/widgets/switch_card_widget.dart';
import 'package:agro_employee_public/design_system/tokens/motion.dart';
import 'package:agro_employee_public/design_system/tokens/spacing.dart';
import '../../../../core/utils/thousands_separator_input_formatter.dart';
import '../../vm/edit_input_rules.dart';

/// «Subsidiya qöşiş» в форме правки: перед открытием и после закрытия
/// шторки (кнопкой или смахиванием) форма субсидии сбрасывается.
class EditSubsidyAddRow extends ConsumerWidget {
  final EditVM viewModel;
  const EditSubsidyAddRow({super.key, required this.viewModel});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.xs),
      child: FormAddRow(
        label: "Subsidiya qöşiş",
        inset: 0,
        onPressed: () {
          viewModel.resetSubsudy(ref);
          showFormSheet(
                  context, (_) => EditSubsidyBottomShit(viewModel: viewModel))
              .whenComplete(() {
            if (context.mounted) viewModel.resetSubsudy(ref);
          });
        },
      ),
    );
  }
}

class EditSubsidyBottomShit extends ConsumerStatefulWidget {
  final EditVM viewModel;

  const EditSubsidyBottomShit({super.key, required this.viewModel});

  @override
  ConsumerState<EditSubsidyBottomShit> createState() =>
      _EditSubsidyBottomShitState();
}

class _EditSubsidyBottomShitState extends ConsumerState<EditSubsidyBottomShit> {
  final _money = <TextInputFormatter>[ThousandsSeparatorInputFormatter()];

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

  @override
  Widget build(BuildContext context) {
    final vm = ref.watch(editVm);
    final isEfficiency = ref.watch(switchEfficiency);

    // Получаем текущий год из контроллера для year wheel picker
    final currentSelectedYear = int.tryParse(vm.subsidiyaYear.text.trim());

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
                    key: _key('year'),
                    label: "Subsidiya ajratilgan yil",
                    required: true,
                    hint: "Yilni tanlang",
                    selectedYear: currentSelectedYear,
                    onYearSelected: (year) {
                      _clearError();
                      vm.setSubsidiya(year.toString());
                    },
                    errorText: _errorFor('year'),
                  ),
                  CustomTextFieldWithLabel(
                    key: _key('contract'),
                    controller: vm.subsidiyaContract,
                    onTextChanged: _clearError,
                    hintText: "Raqamni kiriting",
                    label: "Subsidiya şartnoma raqami",
                    required: true,
                    errorText: _errorFor('contract'),
                    maxLength: 50,
                    textCapitalization: TextCapitalization.characters,
                    inputFormatters: [
                      FilteringTextInputFormatter.allow(
                          ValidationUtils.nameCharsetFormatter)
                    ],
                  ),
                  CustomTextFieldWithLabel(
                    key: _key('amount'),
                    controller: vm.subsidiyaAmount,
                    onTextChanged: _clearError,
                    hintText: "Miqdorni kiriting",
                    keyboardType: TextInputType.number,
                    label: "Ajratilgan subsidiya miqdori",
                    required: true,
                    suffixText: "söm",
                    errorText: _errorFor('amount'),
                    // 15 цифр + разделители, как в create.
                    maxLength: 19,
                    inputFormatters: _money,
                  ),
                  DropdownWithLabel(
                    key: _key('direction'),
                    items: AppLocalizedMaps.subsidyTypes,
                    hint: "Tanlang",
                    selectedValue: vm.selectedEnergy,
                    label: "Subsidiya ajratilgan yönaliş",
                    required: true,
                    errorText: _errorFor('direction'),
                    onChanged: (value) {
                      _clearError();
                      vm.setEnergy(value);
                    },
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  CustomSwitchCard(
                    label: "Subsidiya samaradormi?",
                    switchValue: isEfficiency,
                    onChanged: (value) {
                      ref.read(switchEfficiency.notifier).state = value;
                    },
                  ),
                ],
              ),
            ),
          ),
          SheetActions(
            confirmLabel: AppStrings.buttonAdd,
            onCancel: () => Navigator.pop(context),
            onConfirm: () {
              final error = _validate(vm);
              if (error != null) {
                HapticFeedback.heavyImpact();
                setState(() => _error = error);
                _scrollToError(error.$1);
                SemanticsService.sendAnnouncement(
                    View.of(context), error.$2, Directionality.of(context));
                return;
              }
              HapticFeedback.lightImpact();
              vm.addSubsidiyaList(ref);
              Navigator.pop(context);
            },
          ),
        ],
      ),
    );
  }

  (String, String)? _validate(EditVM vm) {
    if (vm.subsidiyaYear.text.trim().isEmpty) {
      return ('year', "Subsidiya ajratilgan yilni tanlang");
    }
    // Та же сверка есть в validateFields: год сада могут поменять позже.
    final garden = vm.gardenYear;
    if (yearBeforeGarden(int.tryParse(vm.subsidiyaYear.text.trim()), garden)) {
      return (
        'year',
        "Subsidiya yili boğ barpo etilgan yildan ($garden) oldin bölişi mumkin emas"
      );
    }
    final contractNum = vm.subsidiyaContract.text.trim().toUpperCase();
    if (contractNum.isEmpty) {
      return ('contract', "Subsidiya şartnoma raqamini kiriting");
    }
    if (vm.selectedEditSubsidy.any(
        (s) => (s.contractNumber ?? '').trim().toUpperCase() == contractNum)) {
      return ('contract', "Bu şartnoma raqami allaqaçon qöşilgan");
    }
    final amount = int.tryParse(
            vm.subsidiyaAmount.text.replaceAll(RegExp(r'[^0-9]'), '')) ??
        0;
    if (amount <= 0) {
      return ('amount', "Ajratilgan subsidiya miqdorini kiriting");
    }
    if (vm.selectedEnergy == null) {
      return ('direction', "Subsidiya yönalişini tanlang");
    }
    return null;
  }
}
