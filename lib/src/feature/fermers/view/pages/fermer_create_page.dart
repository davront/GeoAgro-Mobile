import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:go_router/go_router.dart';

import 'package:agro_employee_public/design_system/components/banners.dart';
import 'package:agro_employee_public/design_system/tokens/adaptive_colors.dart';
import 'package:agro_employee_public/design_system/tokens/spacing.dart';
import '../../../../core/utils/validation_utils.dart';
import '../../vm/fermer_create_vm.dart';
import '../../../../core/widgets/custom_app_bar_widget.dart';
import '../../../../core/widgets/main_button.dart';
import '../../../../core/tools/uzbek_phone_formatter.dart';
import 'package:agro_employee_public/design_system/utils/responsive.dart';
import '../widgets/farmer_form.dart';

final fermerCreatePageVM =
    ChangeNotifierProvider.autoDispose<FermerCreateVm>((ref) {
  return FermerCreateVm();
});

class FermerCreatePage extends ConsumerStatefulWidget {
  const FermerCreatePage({super.key});

  @override
  ConsumerState<FermerCreatePage> createState() => _FermerCreatePageState();
}

class _FermerCreatePageState extends ConsumerState<FermerCreatePage>
    with FarmerFormReveal {
  int _shakes = 0;
  bool _done = false;

  Future<void> _submit(FermerCreateVm vm) async {
    FocusScope.of(context).unfocus();
    if (vm.validateAll()) {
      final result = await vm.createFermer();
      if (!mounted) return;
      if (!result) {
        HapticFeedback.heavyImpact();
        setState(() => _shakes++);
        revealField(vm.firstInvalid);
        AppSnackBar.error(context,
            message: vm.errorMessage ?? "Xatolik yuz berdi");
      } else {
        HapticFeedback.lightImpact();
        _done = true;
        AppSnackBar.success(context, message: "Yangi fermer qöşildi");
        context.pop(true);
      }
    } else {
      HapticFeedback.heavyImpact();
      setState(() => _shakes++);
      // Без тоста: ошибки уже под полями (TalkBack читает их сам), а
      // тост закрыл бы нижние поля.
      revealField(vm.firstInvalid);
    }
  }

  Future<void> _onPopBlocked() async {
    if (await confirmDiscardFarmerChanges(context) && mounted) {
      _done = true; // больше не спрашивать
      context.pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final vm = ref.watch(fermerCreatePageVM);
    final nameFormatters = [
      FilteringTextInputFormatter.allow(ValidationUtils.nameCharsetFormatter),
      LengthLimitingTextInputFormatter(100),
    ];
    return PopScope(
      canPop: _done || !vm.isDirty,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _onPopBlocked();
      },
      child: Scaffold(
        backgroundColor: context.colors.background,
        appBar: CustomAppBarWidget(
          title: "Fermer qöşiş",
          canPop: true,
          // maybePop — чтобы сработал PopScope.
          onBackPressed: () => Navigator.of(context).maybePop(),
        ),
        bottomNavigationBar: FarmerSaveBar(
          child: MainButton(
            text: "Fermer qöşiş",
            isLoading: vm.isLoading,
            // Автозаполнение ещё пишет в поля — не отправлять старое.
            isEnabled: !vm.isOrgInfoLoading,
            onTap: () => _submit(vm),
          ),
        ),
        // Сверху, а не по центру: короткая форма не «прыгает» при ошибках.
        body: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: Responsive.getMaxContentWidth(context),
            ),
            child: GestureDetector(
              onTap: () => FocusScope.of(context).unfocus(),
              // Не ListView: все поля построены, к ошибочному можно докрутить.
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(
                    AppSpacing.screenPadding, AppSpacing.sm,
                    AppSpacing.screenPadding, AppSpacing.lg),
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    FarmerFormGroup(children: [
                      FarmerFormField(
                        key: fieldKey(vm.inn),
                        label: "INN",
                        required: true,
                        controller: vm.inn,
                        hintText: "9 ta raqam",
                        errorText: vm.innError,
                        helperText: vm.orgInfoError,
                        shakeTrigger: _shakes,
                        keyboardType: TextInputType.number,
                        onBlur: () => vm.touch(vm.inn),
                        inputFormatters: [
                          FilteringTextInputFormatter.digitsOnly,
                          LengthLimitingTextInputFormatter(9),
                        ],
                        trailing: FarmerLookupButton(
                          isLoading: vm.isOrgInfoLoading,
                          icon: Icons.search_rounded,
                          tooltip: "Taşkilotni INN böyiça topiş",
                          onPressed: vm.fetchOrgInfoByInn,
                        ),
                      ),
                      FarmerFormField(
                        key: fieldKey(vm.name),
                        label: "Taşkilot nomi",
                        required: true,
                        controller: vm.name,
                        hintText: "Firma nomi",
                        errorText: vm.nameError,
                        shakeTrigger: _shakes,
                        maxLength: 100,
                        textCapitalization: TextCapitalization.words,
                        onBlur: () => vm.touch(vm.name),
                        inputFormatters: nameFormatters,
                      ),
                      FarmerFormField(
                        key: fieldKey(vm.establishedYear),
                        label: "Yaratilgan yili",
                        required: true,
                        controller: vm.establishedYear,
                        hintText: "Masalan: 2015",
                        errorText: vm.establishedYearError,
                        shakeTrigger: _shakes,
                        keyboardType: TextInputType.number,
                        maxLength: 4,
                        onBlur: () => vm.touch(vm.establishedYear),
                        inputFormatters: [
                          FilteringTextInputFormatter.digitsOnly
                        ],
                      ),
                    ]),
                    SizedBox(height: 24.r),
                    FarmerFormGroup(children: [
                      FarmerFormField(
                        key: fieldKey(vm.founderName),
                        label: "Asosçi",
                        required: true,
                        controller: vm.founderName,
                        hintText: "Familiya Ism",
                        errorText: vm.founderNameError,
                        shakeTrigger: _shakes,
                        maxLength: 100,
                        textCapitalization: TextCapitalization.words,
                        onBlur: () => vm.touch(vm.founderName),
                        inputFormatters: nameFormatters,
                      ),
                      FarmerFormField(
                        key: fieldKey(vm.directorName),
                        label: "Rahbar",
                        required: true,
                        controller: vm.directorName,
                        hintText: "Familiya Ism",
                        errorText: vm.directorNameError,
                        shakeTrigger: _shakes,
                        maxLength: 100,
                        textCapitalization: TextCapitalization.words,
                        onBlur: () => vm.touch(vm.directorName),
                        inputFormatters: nameFormatters,
                      ),
                    ]),
                    SizedBox(height: 24.r),
                    FarmerFormGroup(children: [
                      FarmerFormField(
                        key: fieldKey(vm.phoneNumber),
                        label: "Telefon raqam",
                        required: true,
                        controller: vm.phoneNumber,
                        hintText: "+998 90 123-45-67",
                        errorText: vm.phoneNumberError,
                        shakeTrigger: _shakes,
                        keyboardType: TextInputType.phone,
                        onBlur: () => vm.touch(vm.phoneNumber),
                        inputFormatters: [UzbekPhoneFormatter()],
                      ),
                      FarmerFormField(
                        key: fieldKey(vm.address),
                        label: "Manzil",
                        required: true,
                        controller: vm.address,
                        hintText: "Orientir, manzil",
                        errorText: vm.addressError,
                        shakeTrigger: _shakes,
                        maxLength: 200,
                        maxLines: 3,
                        textCapitalization: TextCapitalization.sentences,
                        textInputAction: TextInputAction.done,
                        onBlur: () => vm.touch(vm.address),
                        inputFormatters: [
                          FilteringTextInputFormatter.allow(
                              ValidationUtils.addressCharsetFormatter),
                          LengthLimitingTextInputFormatter(200),
                        ],
                      ),
                    ]),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
