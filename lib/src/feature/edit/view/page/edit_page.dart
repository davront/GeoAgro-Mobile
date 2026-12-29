import 'package:agro_employee_public/src/core/widgets/custom_app_bar_widget.dart';
import 'package:agro_employee_public/src/core/widgets/main_button.dart';
import 'package:agro_employee_public/src/core/widgets/year_wheel_picker.dart';
import 'package:agro_employee_public/src/feature/detail_page/view/widgets/detail_dropdown_widget.dart';
import 'package:agro_employee_public/src/feature/edit/view/widgets/images_upload_widget.dart';
import 'package:agro_employee_public/src/feature/edit/view/widget/edit_subsidy_bottom_shit.dart'
    show EditSubsidyAddRow;
import 'package:agro_employee_public/src/feature/edit/view/widget/edit_subsidy_list.dart';
import 'package:agro_employee_public/src/feature/edit/vm/edit_vm.dart';
import 'package:agro_employee_public/src/core/utils/area_format.dart';
import 'package:flutter/material.dart';
import 'package:agro_employee_public/design_system/components/controls.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart' show StateProvider;
import 'package:go_router/go_router.dart';
import 'package:lottie/lottie.dart';
import 'package:flutter/services.dart';
import 'package:geolocator/geolocator.dart' show Geolocator;
import '../../../../core/storage/draft_store.dart';
import '../../../../core/utils/thousands_separator_input_formatter.dart';
import '../../../../core/utils/validation_utils.dart';
import '../../../../../localization/app_strings.dart';
import '../../../../core/widgets/error_state_widget.dart';
import '../../../../core/widgets/doc_file_row.dart';
import '../../../../../design_system/components/banners.dart';
import 'package:agro_employee_public/design_system/tokens/adaptive_colors.dart';
import '../../../../../design_system/tokens/motion.dart';
import '../../../../../design_system/tokens/spacing.dart';
import '../../../../../design_system/tokens/typography.dart';
import '../../../detail_page/view/widgets/border_widget.dart';
import '../../../detail_page/view/widgets/created_time_widget.dart';
import '../../../detail_page/view/widgets/detail_text_fild_widget.dart';
import '../../../detail_page/view/widgets/productivity_indicator_widget.dart';
import '../../../detail_page/view/widgets/switch_card_widget.dart';
import '../../../detail_page/view/widgets/form_style.dart';
import '../../../home/view/pages/home_page.dart' show homePageVM;
import '../widget/edit_dialogs.dart';
import '../widget/edit_contour_section.dart';
import '../widget/edit_fruit_area.dart';
import '../widget/edit_fruit_button.dart';
import '../../vm/edit_input_rules.dart';
import '../../../detail_page/view/widgets/sub_area_draw_row.dart';
import '../../../google_map/sub_area_request.dart';
import 'package:agro_employee_public/design_system/utils/responsive.dart';
import 'package:agro_employee_public/src/core/widgets/gps_required_banner.dart';

class EditPage extends ConsumerStatefulWidget {
  final int id;
  const EditPage({super.key, required this.id});

  @override
  ConsumerState<EditPage> createState() => _EditPageState();
}

class _EditPageState extends ConsumerState<EditPage>
    with WidgetsBindingObserver {
  bool _hasLoadedData = false;
  // Экран уже закрывается (сохранили или отказались от правок) — черновик
  // при сворачивании во время анимации ухода не пишем.
  bool _closing = false;

  // Поле с ошибкой (ключ бэка или проверки формы) → виджет для
  // автоскролла. Подсветку рисуют сами поля по edit.erroredField.
  final Map<String, GlobalKey> _fieldKeys = {
    for (final f in const [
      'garden_established_year',
      'coordinates',
      'plantation_type',
      'type_choice',
      'subtype',
      'land_type',
      'not_usable_area',
      'empty_area',
      'deal_number',
      'deal_date',
      'deal_file',
      'resolution_number',
      'resolution_date',
      'resolution_file',
      'kontur_number',
      'investments',
      'investment_xorijiy',
      'investment_mahalliy',
      'irrigation_area',
      'irrigation_systems_count',
      'subsidies',
      'trellis',
      'trellis_temir_area',
      'trellis_temir_count',
      'trellis_beton_area',
      'trellis_beton_count',
      'reservoirs',
      'fruit_areas',
      'total_area',
      'images',
    ])
      f: GlobalKey(),
  };

  void _scrollToErroredField(String? fieldName) {
    // Поля объёма (reservoir_beton_0 …) — скролл к блоку суv havzasi.
    final key = _fieldKeys[fieldName] ??
        (fieldName != null && fieldName.startsWith('reservoir')
            ? _fieldKeys['reservoirs']
            : null);
    if (key?.currentContext == null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final ctx = key!.currentContext;
      if (ctx == null) return;
      Scrollable.ensureVisible(
        ctx,
        duration: AppMotion.of(context, AppMotion.page),
        curve: AppMotion.easeOut,
        alignment: 0.2,
      );
    });
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (_closing) return;
    final edit = ref.read(editVm);
    // Вернулись из настроек GPS — проверяем снова.
    if (state == AppLifecycleState.resumed &&
        edit.onSiteChecked &&
        edit.onSiteError != null) {
      _checkOnSite();
      return;
    }
    // Форма ещё закрыта — черновик не трогаем (снимок без правок стёр бы его).
    if (!edit.onSiteReady) return;
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive) {
      edit.saveDraftSnapshot(ref, widget.id);
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Загружаем данные только один раз при первой инициализации
    if (!_hasLoadedData) {
      _hasLoadedData = true;
      WidgetsBinding.instance.addPostFrameCallback((_) => _load());
    }
  }

  Future<void> _load() async {
    final vm = ref.read(editVm);
    // Загружаем информацию о пользователе (isSpecialUser)
    vm.loadUserInfo();
    vm.onSiteChecked = false;
    await vm.getPlantationDetail(ref, widget.id);
    if (!mounted || vm.loadError != null) return;
    await _checkOnSite();
  }

  /// Форма открывается только у плантации (GPS + limit_km), черновик —
  /// после проверки.
  Future<void> _checkOnSite() async {
    final vm = ref.read(editVm);
    await vm.checkOnSite();
    if (!mounted ||
        !vm.onSiteReady ||
        !await vm.restoreDraft(ref, widget.id) ||
        !mounted) {
      return;
    }
    AppSnackBar.show(
      context,
      message: "Saqlanmagan özgarişlar tiklandi",
      actionLabel: "Bekor qiliş",
      onAction: () async {
        await DraftStore.instance.clearEditDraft(widget.id);
        if (mounted) ref.read(editVm).getPlantationDetail(ref, widget.id);
      },
    );
  }

  /// Назад: при несохранённых правках — подтверждение; во время
  /// сохранения выход заблокирован.
  Future<void> _leave() async {
    final edit = ref.read(editVm);
    if (edit.isBusy) {
      AppSnackBar.info(context, message: "Saqlanmoqda, kuting…");
      return;
    }
    if (edit.hasUnsavedChanges(ref)) {
      final leave = await confirmEditAction(
        context,
        title: "Özgarişlar saqlanmagan",
        message: "Çiqsangiz, kiritilgan özgarişlar yöqoladi.",
        confirmLabel: "Çiqiş",
        cancelLabel: "Qoliş",
      );
      if (!leave || !mounted) return;
    }
    // Черновик стираем, только если форма загрузилась и юзер его видел;
    // черновик другого экрана той же плантации не трогаем.
    if (!edit.isLoading && edit.loadError == null && edit.onSiteReady) {
      edit.clearDraftIfOwn(widget.id);
    }
    _pop();
  }

  void _pop([Object? result]) {
    _closing = true;
    final navigator = Navigator.of(context);
    if (navigator.canPop()) {
      navigator.pop(result);
    } else {
      context.go('/');
    }
  }

  Future<void> _save() async {
    final edit = ref.read(editVm);
    if (edit.isBusy) return;
    FocusScope.of(context).unfocus();

    final ok = await edit.saveAllChanges(ref, widget.id);
    if (!mounted) return;
    if (!ok) {
      HapticFeedback.heavyImpact();
      AppSnackBar.error(context,
          message: edit.errorMessage ?? "Saqlaşda xatolik yuz berdi",
          actionLabel: edit.locationDeniedForever ? "Sozlamalar" : null,
          onAction:
              edit.locationDeniedForever ? Geolocator.openAppSettings : null);
      _scrollToErroredField(edit.erroredField);
      return;
    }

    HapticFeedback.lightImpact();
    final warning = edit.saveWarning;
    if (warning != null) {
      AppSnackBar.show(context,
          message: warning,
          type: AppBannerType.warning,
          duration: const Duration(seconds: 6));
    } else {
      AppSnackBar.success(context,
          message: "Maʼlumotlar muvaffaqiyatli yangilandi");
    }
    // Список на главной под этим экраном — обновляем его.
    try {
      ref.read(homePageVM).getPlantationsModel(isLoadMore: false);
    } catch (_) {}
    _pop(true);
  }

  Future<void> _addKontur(EditVM edit) async {
    final error = edit.addKonturNumber();
    if (error != null) AppSnackBar.warning(context, message: error);
  }

  Future<void> _pickDoc(EditVM edit, {required bool isDeal}) async {
    final error = await edit.pickDocFile(isDeal: isDeal);
    if (error != null && mounted) AppSnackBar.error(context, message: error);
  }

  List<Widget> _reservoirFields(
    EditVM edit,
    List<TextEditingController> controllers, {
    required String keyPrefix,
    required void Function(int) onRemove,
    required VoidCallback onAdd,
  }) {
    return [
      for (int i = 0; i < controllers.length; i++)
        Padding(
          padding: EdgeInsets.only(top: i == 0 ? AppSpacing.ms : 0),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: CustomTextFieldWithLabel(
                  controller: controllers[i],
                  onTextChanged: edit.onFieldChanged,
                  label: controllers.length > 1
                      ? "${i + 1}-havza hajmi"
                      : "Havza hajmi",
                  hintText: "Masalan: 500",
                  suffixText: "m³",
                  errorText: edit.errorFor('${keyPrefix}_$i'),
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  inputFormatters: _volume,
                ),
              ),
              if (controllers.length > 1)
                Padding(
                  padding: const EdgeInsets.only(
                      left: AppSpacing.xs, bottom: AppSpacing.ms),
                  child: IconButton(
                    tooltip: AppStrings.buttonDelete,
                    icon: Icon(Icons.delete_outline,
                        color: context.colors.destructive),
                    onPressed: () => onRemove(i),
                  ),
                ),
            ],
          ),
        ),
      Align(
        alignment: Alignment.centerLeft,
        child: TextButton.icon(
          onPressed: onAdd,
          icon: const Icon(Icons.add),
          label: const Text("Yana qöşiş"),
        ),
      ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _leave();
      },
      child: _buildBody(context),
    );
  }

  Widget _buildBody(BuildContext context) {
    final edit = ref.watch(editVm);
    final isTomchi = ref.watch(switchTomchi);
    final isFertile = ref.watch(switchIsFertile);
    final isTrellis = ref.watch(switchTrellis);
    final isTrellisTemit = ref.watch(switchTrellisTemir);
    final isTrellisBeton = ref.watch(switchTrellisBeton);
    final isReservoirs = ref.watch(switchReservoirs);
    final errored = edit.erroredField;
    const title = "Tahrirlaş (joyida)";

    if (edit.isLoading || (edit.loadError == null && !edit.onSiteChecked)) {
      return Scaffold(
        backgroundColor: context.colors.background,
        appBar: CustomAppBarWidget(
            title: edit.isLoading
                ? "Maʼlumotlar yuklanmoqda…"
                : "Joylaşuv tekşirilmoqda…",
            canPop: true,
            onBackPressed: _leave),
        body: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Lottie.asset(
                'assets/lotties/search.json',
                width: 200,
                height: 200,
                fit: BoxFit.contain,
                animate: !MediaQuery.disableAnimationsOf(context),
              ),
              // GPS-фикс в поле может идти до 30 с — без подсказки
              // это выглядит как зависание.
              if (!edit.isLoading)
                Padding(
                  padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.screenPadding),
                  child: Text(
                    "GPS signal qidirilmoqda. Oçiq joyda bu 30 soniyagaça "
                    "vaqt olişi mumkin",
                    textAlign: TextAlign.center,
                    style: AppTypography.secondary(context)
                        .copyWith(color: context.colors.textSecondary),
                  ),
                ),
            ],
          ),
        ),
      );
    }
    if (edit.loadError != null) {
      return Scaffold(
        backgroundColor: context.colors.background,
        appBar: CustomAppBarWidget(
            title: title, canPop: true, onBackPressed: _leave),
        body: ErrorStateWidget(
          errorMessage: edit.loadError!,
          onTap: _load,
        ),
      );
    }
    if (edit.onSiteError != null) {
      final openSettings = edit.locationServiceOff
          ? Geolocator.openLocationSettings
          : edit.locationDeniedForever
              ? Geolocator.openAppSettings
              : null;
      return Scaffold(
        backgroundColor: context.colors.background,
        appBar: CustomAppBarWidget(
            title: title, canPop: true, onBackPressed: _leave),
        body: ErrorStateWidget(
          errorMessage: edit.onSiteError!,
          onTap: _checkOnSite,
          secondary: openSettings == null
              ? null
              : TextButton(
                  onPressed: openSettings,
                  child: const Text("Sozlamalar"),
                ),
        ),
      );
    }

    return Scaffold(
      backgroundColor: context.colors.background,
      resizeToAvoidBottomInset: true,
      appBar:
          CustomAppBarWidget(title: title, canPop: true, onBackPressed: _leave),
      body: GpsRequiredBanner(
          child: Center(
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: Responsive.getMaxContentWidth(context),
          ),
          child: SingleChildScrollView(
            // Клавиатуру уже учитывает resizeToAvoidBottomInset; снизу —
            // только системная панель (edge-to-edge).
            padding: EdgeInsets.only(
              left: AppSpacing.screenPadding,
              right: AppSpacing.screenPadding,
              top: AppSpacing.screenPadding,
              bottom: MediaQuery.paddingOf(context).bottom +
                  AppSpacing.screenPadding,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                FormSection(children: [
                  YearWheelPicker(
                    key: _fieldKeys['garden_established_year'],
                    label: AppStrings.fieldGardenYear,
                    hint: "Yilni tanlang",
                    startYear: 1950,
                    selectedYear: edit.selectedDate?.year,
                    onYearSelected: (year) =>
                        edit.setSelectedDate(DateTime(year)),
                    errorText: edit.errorFor('garden_established_year'),
                    required: true,
                  ),
                  ExcludeSemantics(
                    child: FormFieldLabel("Plantatsiya turi",
                        key: _fieldKeys['plantation_type'], required: true),
                  ),
                  AppSegmentedControl<int>(
                    segments: AppLocalizedMaps.plantationTypes,
                    selected: edit.selectedPlantationType,
                    onChanged: edit.setPlantationType,
                    semanticLabel:
                        "Plantatsiya turi, ${AppStrings.requiredSuffix}",
                    hasError: edit.errorFor('plantation_type') != null,
                  ),
                  // Под капсулой 32 dp пустые 8 dp полосы 48 — ошибку
                  // поднимаем, чтобы не отрывалась от сегментов.
                  Transform.translate(
                    offset: const Offset(0, -AppSpacing.sm),
                    child: FormErrorText(edit.errorFor('plantation_type')),
                  ),
                  const SizedBox(height: AppSpacing.ms),
                  if (edit.selectedPlantationType == 1)
                    DropdownWithLabel(
                      key: _fieldKeys['type_choice'],
                      label: "Boğ turi",
                      required: true,
                      items: AppLocalizedMaps.bogTypes,
                      hint: "Tanlang",
                      selectedValue: edit.selectedBogType,
                      errorText: edit.errorFor('type_choice'),
                      onChanged: (value) {
                        edit.setBogType(value);
                      },
                    ),
                  if (edit.selectedPlantationType == 1 &&
                      edit.selectedBogType == 1)
                    DropdownWithLabel(
                      key: _fieldKeys['subtype'],
                      label: "Intensiv boğ turi",
                      required: true,
                      items: AppLocalizedMaps.bogSubtypes,
                      hint: "Tanlang",
                      selectedValue: edit.selectedBogSubtype,
                      errorText: edit.errorFor('subtype'),
                      onChanged: (value) {
                        edit.setBogSubtype(value);
                      },
                    ),
                  // 2 = Uzumzor, 3 = Issiqxona (per setup.dart)
                  if (edit.selectedPlantationType == 3)
                    DropdownWithLabel(
                      key: _fieldKeys['type_choice'],
                      label: "Issiqxona turi",
                      required: true,
                      hint: "Tanlang",
                      items: AppLocalizedMaps.issiqxonaTypes,
                      selectedValue: edit.selectedIssiqxonaType,
                      errorText: edit.errorFor('type_choice'),
                      onChanged: (value) {
                        edit.setIssiqxonaType(value);
                      },
                    ),
                  if (edit.selectedPlantationType == 2)
                    DropdownWithLabel(
                      key: _fieldKeys['type_choice'],
                      label: "Uzumzor turi",
                      required: true,
                      hint: "Tanlang",
                      items: AppLocalizedMaps.uzumTypes,
                      selectedValue: edit.selectedUzumType,
                      errorText: edit.errorFor('type_choice'),
                      onChanged: (value) {
                        edit.setUzumType(value);
                      },
                    ),
                  DropdownWithLabel(
                    key: _fieldKeys['land_type'],
                    label: "Yer turi",
                    required: true,
                    hint: "Tanlang",
                    items: AppLocalizedMaps.yerTuri,
                    selectedValue: edit.selectedYerTuri,
                    errorText: edit.errorFor('land_type'),
                    onChanged: edit.setYerTuri,
                  ),
                ]),
                FormSection(children: [
                  ProductivityIndicator(
                    value: edit.unumdorlikValue,
                    onChanged: (newValue) {
                      edit.setUnumdorlikValue(newValue);
                    },
                  ),
                  CustomTextFieldWithLabel(
                    key: _fieldKeys['not_usable_area'],
                    controller: edit.notUsableArea,
                    onTextChanged: edit.onAreaChanged,
                    hintText: "Masalan: 0,5",
                    label: "Foydalanişga yaroqsiz maydon",
                    required: true,
                    suffixText: "ga",
                    errorText: edit.errorFor('not_usable_area'),
                    readOnly: edit.hasSubArea(SubAreaKind.notUsable),
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    inputFormatters: _area,
                  ),
                  SubAreaDrawRow(form: edit, kind: SubAreaKind.notUsable),
                  CustomTextFieldWithLabel(
                    key: _fieldKeys['empty_area'],
                    controller: edit.emptyArea,
                    onTextChanged: edit.onAreaChanged,
                    hintText: "Masalan: 0,5",
                    label: "Oçiq maydon",
                    required: true,
                    suffixText: "ga",
                    errorText: edit.errorFor('empty_area'),
                    readOnly: edit.hasSubArea(SubAreaKind.empty),
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    inputFormatters: _area,
                  ),
                  SubAreaDrawRow(form: edit, kind: SubAreaKind.empty),
                ]),
                EditDocumentsSection(
                  edit: edit,
                  fieldKeys: _fieldKeys,
                  onPick: (isDeal) => _pickDoc(edit, isDeal: isDeal),
                ),
                FormSection(
                  key: _fieldKeys['kontur_number'],
                  children: [
                    EditKonturInput(
                      edit: edit,
                      onAdd: () => _addKontur(edit),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    EditKonturChips(edit: edit),
                    const SizedBox(height: AppSpacing.ms),
                  ],
                ),
                EditInvestmentCards(edit: edit, fieldKeys: _fieldKeys),
                const SizedBox(height: AppSpacing.md),
                CustomSwitchCard(
                  label: "Tomçilab suğoriladimi?",
                  switchValue: isTomchi,
                  onChanged: (value) {
                    edit.onFieldChanged();
                    ref.read(switchTomchi.notifier).state = value;
                    if (!value) {
                      edit.irrigationAreaController.clear();
                      edit.irrigationSystemsCount.clear();
                    }
                  },
                  childWidgets: [
                    BorderWidget(
                      children: [
                        Padding(
                          key: _fieldKeys['irrigation_area'],
                          padding: const EdgeInsets.only(top: AppSpacing.ms),
                          child: CustomTextFieldWithLabel(
                            controller: edit.irrigationAreaController,
                            onTextChanged: edit.onFieldChanged,
                            label: "Suğoriladigan maydon",
                            hintText: "0",
                            suffixText: "ga",
                            errorText: edit.errorFor('irrigation_area'),
                            keyboardType: const TextInputType.numberWithOptions(
                                decimal: true),
                            inputFormatters: _area,
                          ),
                        ),
                        CustomTextFieldWithLabel(
                          key: _fieldKeys['irrigation_systems_count'],
                          controller: edit.irrigationSystemsCount,
                          onTextChanged: edit.onFieldChanged,
                          label: "Tizimlar soni",
                          hintText: "0",
                          suffixText: "ta",
                          errorText: edit.errorFor('irrigation_systems_count'),
                          keyboardType: TextInputType.number,
                          inputFormatters: _count,
                          maxLength: 6,
                        ),
                      ],
                    )
                  ],
                ),
                const SizedBox(height: AppSpacing.md),
                EditSubsidyCard(edit: edit, fieldKeys: _fieldKeys),
                const SizedBox(height: AppSpacing.md),
                CustomSwitchCard(
                  key: _fieldKeys['trellis'],
                  label: "Şpaller örnatilganmi?",
                  switchValue: isTrellis,
                  onChanged: (value) {
                    edit.onFieldChanged();
                    ref.read(switchTrellis.notifier).state = value;
                    if (!value) {
                      ref.read(switchTrellisTemir.notifier).state = false;
                      ref.read(switchTrellisBeton.notifier).state = false;
                      edit.trellisTemirInstalledArea.clear();
                      edit.trellisTemirCount.clear();
                      edit.trellisBetonInstalledArea.clear();
                      edit.trellisBetonCount.clear();
                    }
                  },
                  childWidgets: [
                    BorderWidget(
                      children: [
                        FormErrorText(edit.errorFor('trellis')),
                        for (final (name, label, on, area, count) in [
                          (
                            'temir',
                            "Temir",
                            isTrellisTemit,
                            edit.trellisTemirInstalledArea,
                            edit.trellisTemirCount
                          ),
                          (
                            'beton',
                            "Beton",
                            isTrellisBeton,
                            edit.trellisBetonInstalledArea,
                            edit.trellisBetonCount
                          ),
                        ]) ...[
                          if (name == 'beton')
                            const SizedBox(height: AppSpacing.ms),
                          CustomSwitchCard(
                            label: "$label şpaller",
                            switchValue: on,
                            onChanged: (value) {
                              edit.onFieldChanged();
                              ref
                                  .read((name == 'temir'
                                          ? switchTrellisTemir
                                          : switchTrellisBeton)
                                      .notifier)
                                  .state = value;
                            },
                            childWidgets: [
                              Padding(
                                key: _fieldKeys['trellis_${name}_area'],
                                padding:
                                    const EdgeInsets.only(top: AppSpacing.ms),
                                child: CustomTextFieldWithLabel(
                                  controller: area,
                                  onTextChanged: edit.onFieldChanged,
                                  label: "Örnatilgan maydon",
                                  hintText: "0",
                                  suffixText: "ga",
                                  errorText:
                                      edit.errorFor('trellis_${name}_area'),
                                  keyboardType:
                                      const TextInputType.numberWithOptions(
                                          decimal: true),
                                  inputFormatters: _area,
                                ),
                              ),
                              CustomTextFieldWithLabel(
                                key: _fieldKeys['trellis_${name}_count'],
                                controller: count,
                                onTextChanged: edit.onFieldChanged,
                                label: "Şpaller soni",
                                hintText: "0",
                                suffixText: "ta",
                                errorText:
                                    edit.errorFor('trellis_${name}_count'),
                                keyboardType: TextInputType.number,
                                inputFormatters: _count,
                                maxLength: 6,
                              ),
                            ],
                          ),
                        ],
                      ],
                    )
                  ],
                ),
                const SizedBox(height: AppSpacing.md),
                CustomSwitchCard(
                  label: "Unumdormi?",
                  switchValue: isFertile,
                  onChanged: (value) {
                    ref.read(switchIsFertile.notifier).state = value;
                  },
                ),
                const SizedBox(height: AppSpacing.md),
                CustomSwitchCard(
                  key: _fieldKeys['reservoirs'],
                  label: "Suv havzasi bormi?",
                  switchValue: isReservoirs,
                  onChanged: (value) {
                    edit.onFieldChanged();
                    ref.read(switchReservoirs.notifier).state = value;
                    if (!value) {
                      ref.read(switchReservoirsBeton.notifier).state = false;
                      ref.read(switchReservoirsQoplamali.notifier).state =
                          false;
                      edit.resetReservoirs();
                    }
                  },
                  childWidgets: [
                    BorderWidget(children: [
                      FormErrorText(edit.errorFor('reservoirs')),
                      Consumer(
                        builder: (context, ref, child) {
                          final edit = ref.watch(editVm);
                          final isReservoirsBeton =
                              ref.watch(switchReservoirsBeton);
                          return CustomSwitchCard(
                            label: "Betonli suv havzasi",
                            switchValue: isReservoirsBeton,
                            onChanged: (value) {
                              edit.onFieldChanged();
                              ref.read(switchReservoirsBeton.notifier).state =
                                  value;
                              if (value &&
                                  edit.reservoirsBetonliVolumes.isEmpty) {
                                edit.initializeReservoirs();
                              }
                            },
                            childWidgets: [
                              if (isReservoirsBeton)
                                ..._reservoirFields(
                                  edit,
                                  edit.reservoirsBetonliVolumes,
                                  keyPrefix: 'reservoir_beton',
                                  onRemove: edit.removeBetonReservoir,
                                  onAdd: edit.addBetonReservoir,
                                ),
                            ],
                          );
                        },
                      ),
                      const SizedBox(height: AppSpacing.ms),
                      Consumer(
                        builder: (context, ref, child) {
                          final edit = ref.watch(editVm);
                          final isReservoirsQoplamali =
                              ref.watch(switchReservoirsQoplamali);
                          return CustomSwitchCard(
                            label: "Qoplamali suv havzasi",
                            switchValue: isReservoirsQoplamali,
                            onChanged: (value) {
                              edit.onFieldChanged();
                              ref
                                  .read(switchReservoirsQoplamali.notifier)
                                  .state = value;
                              if (value &&
                                  edit.reservoirsQoplamaliVolumes.isEmpty) {
                                edit.initializeReservoirs();
                              }
                            },
                            childWidgets: [
                              if (isReservoirsQoplamali)
                                ..._reservoirFields(
                                  edit,
                                  edit.reservoirsQoplamaliVolumes,
                                  keyPrefix: 'reservoir_qoplamali',
                                  onRemove: edit.removeQoplamaliReservoir,
                                  onAdd: edit.addQoplamaliReservoir,
                                ),
                            ],
                          );
                        },
                      ),
                    ])
                  ],
                ),
                const SizedBox(height: AppSpacing.md),
                FormSection(
                  key: _fieldKeys['fruit_areas'],
                  padding: EdgeInsets.zero,
                  children: [
                    const EditFruitButton(),
                    // Справочники для правки фрукта грузятся (до 3 запросов).
                    if (edit.openingDetailIndex != null)
                      const LinearProgressIndicator(minHeight: 2),
                    FormErrorText(edit.errorFor('fruit_areas'),
                        indent: formSectionInset),
                    Padding(
                      padding: EdgeInsets.fromLTRB(
                          AppSpacing.ms,
                          0,
                          AppSpacing.ms,
                          edit.selectedDetails.isEmpty ? 0 : AppSpacing.ms),
                      child: EditFruitArea(
                        selectedDetails: edit.selectedDetails,
                        removeDetailAt: (index) => edit.removeDetailAt(index),
                        editDetailAt: (index, ref, context) =>
                            edit.editDetailAt(index, ref, context),
                      ),
                    ),
                  ],
                ),
                EditContourSection(
                    edit: edit, sectionKey: _fieldKeys['coordinates']),
                // Минимум фото проверяется при сохранении, как в create.
                FormSection(title: "Boğning rasmlari", children: [
                  Consumer(
                    key: _fieldKeys['images'],
                    builder: (context, ref, child) {
                      final required = edit.calculateMinimumPhotosRequired(ref);
                      final base = required > 4 ? required : 4;
                      // Серверные, потом ещё не отправленные; за ними пустой
                      // слот, пока не упёрлись в лимит фото с бэка.
                      final filled =
                          edit.existingImages.length + edit.newPhotoCount;
                      final wanted = filled + 1 > base ? filled + 1 : base;
                      final limit = edit.imagesLimit;
                      final itemCount = limit == null || wanted <= limit
                          ? wanted
                          : (filled > limit ? filled : limit);
                      return EditImageUploadListWidget(
                        existingImages: edit.existingImages,
                        showImagePicker: edit.showImagePicker,
                        getImageFile: edit.getImageFile,
                        removeExistingImage: edit.removeExistingImage,
                        isUploadingAt: edit.isUploadingAt,
                        itemCount: itemCount,
                      );
                    },
                  ),
                  FormErrorText(edit.errorFor('images')),
                  const SizedBox(height: AppSpacing.ms),
                ]),
                // Отображение общей площади после загрузки изображений
                Consumer(
                  builder: (context, ref, child) {
                    return FormSection(
                      key: _fieldKeys['total_area'],
                      // 14: высота строки как у полей формы.
                      padding: const EdgeInsets.symmetric(
                          horizontal: AppSpacing.md, vertical: 14),
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                "Umumiy maydon",
                                style: AppTypography.body(context).copyWith(
                                  color: errored == 'total_area'
                                      ? context.colors.error
                                      : context.colors.textPrimary,
                                ),
                              ),
                            ),
                            TweenAnimationBuilder<double>(
                              tween: Tween(end: edit.getTotalArea(ref)),
                              duration: AppMotion.of(context, AppMotion.normal),
                              curve: AppMotion.easeOut,
                              builder: (context, v, _) => Text(
                                formatHectares(v),
                                style: AppTypography.title(context).copyWith(
                                  color: context.colors.textPrimary,
                                  fontFeatures: const [
                                    FontFeature.tabularFigures()
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                        FormErrorText(edit.errorFor('total_area')),
                      ],
                    );
                  },
                ),
                EditCommentField(edit: edit),
                const SizedBox(height: AppSpacing.sm),
                MainButton(
                  text: "Özgarişlarni saqlaş",
                  isLoading: edit.isBusy,
                  onTap: _save,
                ),
                // GPS-фикс перед сохранением занимает до 5 с — говорим, чего ждём.
                if (edit.isLocating)
                  Padding(
                    padding: const EdgeInsets.only(top: AppSpacing.sm),
                    child: Semantics(
                      liveRegion: true,
                      child: Text(
                        "Joylaşuv aniqlanmoqda…",
                        textAlign: TextAlign.center,
                        style: AppTypography.bodySmall(context)
                            .copyWith(color: context.colors.textSecondary),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      )),
    );
  }
}

const _area = <TextInputFormatter>[EditDecimalFormatter()];
const _volume = <TextInputFormatter>[EditDecimalFormatter(maxDecimals: 2)];
final _count = <TextInputFormatter>[FilteringTextInputFormatter.digitsOnly];

/// Поле ввода контура + «Qöşiş» (неактивна, пока поле пустое). После
/// добавления фокус остаётся в поле — следующий контур вводится сразу.
class EditKonturInput extends StatelessWidget {
  final EditVM edit;
  final VoidCallback onAdd;

  const EditKonturInput({super.key, required this.edit, required this.onAdd});

  @override
  Widget build(BuildContext context) {
    // Подпись сливается только с полем: кнопка «Qöşiş» — отдельный узел
    // TalkBack, иначе её tap перекрыл бы фокус поля.
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const ExcludeSemantics(
            child: FormFieldLabel(AppStrings.konturLabel, required: true)),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: MergeSemantics(
                child: Semantics(
                  label:
                      '${AppStrings.konturLabel}, ${AppStrings.requiredSuffix}',
                  child: TextField(
                    controller: edit.konturInputController,
                    style: AppTypography.input(context).copyWith(
                      color: context.colors.textPrimary,
                    ),
                    textInputAction: TextInputAction.done,
                    textCapitalization: TextCapitalization.characters,
                    inputFormatters: konturInputFormatters,
                    decoration: formInputDecoration(context,
                        hintText: AppStrings.konturHint,
                        errorText: edit.errorFor('kontur_number')),
                    onChanged: (_) => edit.clearErrorFor('kontur_number'),
                    // onEditingComplete вместо onSubmitted: клавиатура не
                    // закрывается после каждого контура; «Done» на пустом
                    // поле её закрывает.
                    onEditingComplete: () {
                      if (edit.konturInputController.text.trim().isEmpty) {
                        FocusScope.of(context).unfocus();
                      } else {
                        onAdd();
                      }
                    },
                  ),
                ),
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            ValueListenableBuilder<TextEditingValue>(
              valueListenable: edit.konturInputController,
              builder: (context, value, _) => FilledButton(
                onPressed: value.text.trim().isEmpty ? null : onAdd,
                style: FilledButton.styleFrom(
                  minimumSize: const Size(0, AppSpacing.minTouchTarget),
                ),
                child: const Text(AppStrings.buttonAdd),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

/// Şartnoma va qaror: номер, дата, PDF — у каждого своя ошибка и ключ
/// для автоскролла. Общий для joyida и remote.
class EditDocumentsSection extends StatelessWidget {
  final EditVM edit;
  final Map<String, GlobalKey> fieldKeys;
  final void Function(bool isDeal) onPick;

  const EditDocumentsSection({
    super.key,
    required this.edit,
    required this.fieldKeys,
    required this.onPick,
  });

  @override
  Widget build(BuildContext context) {
    List<Widget> group({
      required String prefix,
      required String title,
      required TextEditingController number,
      required DateTime? date,
      required void Function(DateTime?) setDate,
      required String? fileUrl,
      required bool isUploading,
      required bool hasNewFile,
      required bool isDeal,
    }) =>
        [
          CustomTextFieldWithLabel(
            key: fieldKeys['${prefix}_number'],
            controller: number,
            onTextChanged: edit.onFieldChanged,
            hintText: "Raqamni kiriting",
            label: "$title raqami",
            errorText: edit.errorFor('${prefix}_number'),
            maxLength: 50,
            textCapitalization: TextCapitalization.characters,
            inputFormatters: [
              FilteringTextInputFormatter.allow(
                  ValidationUtils.nameCharsetFormatter)
            ],
          ),
          FormFieldLabel("$title sanasi"),
          CreatedTime(
            key: fieldKeys['${prefix}_date'],
            selectedDate: date,
            setSelectedDate: setDate,
            onClear: () => setDate(null),
            semanticLabel: "$title sanasi",
            errorText: edit.errorFor('${prefix}_date'),
          ),
          DocFileRow(
            key: fieldKeys['${prefix}_file'],
            label: "$title fayli (PDF)",
            fileUrl: fileUrl,
            isUploading: isUploading,
            errorText: edit.errorFor('${prefix}_file'),
            // Снять можно только новый, ещё не отправленный файл.
            onClear:
                hasNewFile ? () => edit.clearDocFile(isDeal: isDeal) : null,
            onTap: () => onPick(isDeal),
          ),
        ];

    return FormSection(
      title: "Şartnoma va qaror hujjatlari",
      children: [
        ...group(
          prefix: 'deal',
          title: "Şartnoma",
          number: edit.dealNumberController,
          date: edit.dealDate,
          setDate: edit.setDealDate,
          fileUrl: edit.dealFilePath ?? edit.plantationModel.dealFile,
          isUploading: edit.isUploadingDealFile,
          hasNewFile: edit.dealFilePath != null,
          isDeal: true,
        ),
        // Линия на шаге формы: 12 над ней (низ DocFileRow) и 12 под.
        Divider(height: 0.5, thickness: 0.5, color: context.colors.cardDivider),
        const SizedBox(height: AppSpacing.ms),
        ...group(
          prefix: 'resolution',
          title: "Qaror",
          number: edit.resolutionNumberController,
          date: edit.resolutionDate,
          setDate: edit.setResolutionDate,
          fileUrl:
              edit.resolutionFilePath ?? edit.plantationModel.resolutionFile,
          isUploading: edit.isUploadingResolutionFile,
          hasNewFile: edit.resolutionFilePath != null,
          isDeal: false,
        ),
      ],
    );
  }
}

/// Xorijiy / Mahalliy investitsiya. Ошибка «ни одна не выбрана» — под
/// карточками: поле суммы при выключенном свитче скрыто.
class EditInvestmentCards extends ConsumerWidget {
  final EditVM edit;
  final Map<String, GlobalKey> fieldKeys;

  const EditInvestmentCards(
      {super.key, required this.edit, required this.fieldKeys});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    Widget card(String field, String label, String suffix,
            StateProvider<bool> provider, TextEditingController amount) =>
        CustomSwitchCard(
          label: "$label investitsiya",
          switchValue: ref.watch(provider),
          onChanged: (value) {
            edit.onFieldChanged();
            ref.read(provider.notifier).state = value;
            if (!value) amount.clear();
          },
          childWidgets: [
            const SizedBox(height: AppSpacing.ms),
            CustomTextFieldWithLabel(
              key: fieldKeys[field],
              controller: amount,
              onTextChanged: edit.onFieldChanged,
              label: "$label investitsiya miqdori",
              hintText: "Miqdorni kiriting",
              suffixText: suffix,
              errorText: edit.errorFor(field),
              keyboardType: TextInputType.number,
              inputFormatters: [ThousandsSeparatorInputFormatter()],
            ),
          ],
        );

    return Column(
      key: fieldKeys['investments'],
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        card('investment_xorijiy', "Xorijiy", "\$", switchInvestmentXorjiy,
            edit.investmentXorijiyAmount),
        const SizedBox(height: AppSpacing.md),
        card('investment_mahalliy', "Mahalliy", "söm",
            switchInvestmentMahhalliy, edit.investmentMahhalliyAmount),
        FormErrorText(edit.errorFor('investments'), indent: formSectionInset),
      ],
    );
  }
}

/// «Subsidiya ajratilganmi?» со списком субсидий.
class EditSubsidyCard extends ConsumerWidget {
  final EditVM edit;
  final Map<String, GlobalKey> fieldKeys;

  const EditSubsidyCard(
      {super.key, required this.edit, required this.fieldKeys});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return CustomSwitchCard(
      key: fieldKeys['subsidies'],
      label: "Subsidiya ajratilganmi?",
      switchValue: ref.watch(switchSubsidiya),
      onChanged: (value) {
        edit.onFieldChanged();
        ref.read(switchSubsidiya.notifier).state = value;
      },
      childWidgets: [
        EditSubsidyAddRow(viewModel: edit),
        FormErrorText(edit.errorFor('subsidies')),
        EditSubsidyList(
          selectedList: edit.selectedEditSubsidy,
          removeAt: edit.removeSubsidy,
        ),
      ],
    );
  }
}

/// Izoh: подпись слита с полем для TalkBack, пояснение — в helperText
/// (не исчезает при вводе), длина ограничена.
class EditCommentField extends StatelessWidget {
  final EditVM edit;
  const EditCommentField({super.key, required this.edit});

  @override
  Widget build(BuildContext context) {
    return FormSection(
      children: [
        MergeSemantics(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const FormFieldLabel("Izoh"),
              TextField(
                controller: edit.commentsController,
                maxLines: 4,
                minLines: 2,
                maxLength: 1000,
                maxLengthEnforcement: MaxLengthEnforcement.enforced,
                keyboardType: TextInputType.multiline,
                textInputAction: TextInputAction.newline,
                textCapitalization: TextCapitalization.sentences,
                inputFormatters: [
                  FilteringTextInputFormatter.allow(
                      ValidationUtils.commentCharsetFormatter),
                ],
                style: AppTypography.input(context).copyWith(
                  color: context.colors.textPrimary,
                ),
                decoration:
                    formInputDecoration(context, hintText: "Izohingizni yozing")
                        .copyWith(helperText: "Saqlangandan keyin qöşiladi"),
              ),
              const SizedBox(height: AppSpacing.ms),
            ],
          ),
        ),
      ],
    );
  }
}

class EditKonturChips extends StatelessWidget {
  final EditVM edit;
  const EditKonturChips({super.key, required this.edit});

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: AppSpacing.sm,
      runSpacing: AppSpacing.sm,
      children: [
        for (int i = 0; i < edit.konturNumbers.length; i++)
          Chip(
            label: Text(
              edit.konturNumbers[i],
              style: AppTypography.bodyMedium(context).copyWith(
                color: context.colors.textPrimary,
                fontWeight: FontWeight.w500,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
            onDeleted: () => edit.removeKonturAt(i),
            deleteButtonTooltipMessage: AppStrings.buttonDelete,
            backgroundColor: formFieldFill(context),
            side: BorderSide.none,
            shape: const StadiumBorder(),
            deleteIcon: Icon(
              Icons.cancel_rounded,
              size: 18,
              color: context.colors.textSecondary,
            ),
          ),
      ],
    );
  }
}
