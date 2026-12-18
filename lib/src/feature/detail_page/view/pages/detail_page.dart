import '../../../../../localization/app_strings.dart';
import '../widgets/add_subsidiya_bottom_shit.dart';
import '../widgets/border_widget.dart';
import '../widgets/created_time_widget.dart';
import '../widgets/add_fruit_area.dart';
import '../widgets/productivity_indicator_widget.dart';
import '../widgets/subsidiya_button.dart';
import '../widgets/add_subsidy_list.dart';
import '../widgets/switch_card_widget.dart';
import '../widgets/form_style.dart';
import 'package:agro_employee_public/src/core/utils/area_format.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter/services.dart';

import 'package:agro_employee_public/design_system/components/banners.dart';
import 'package:agro_employee_public/design_system/components/controls.dart';
import 'package:agro_employee_public/design_system/tokens/adaptive_colors.dart';
import '../../../../../design_system/tokens/motion.dart';
import '../../../../../design_system/tokens/spacing.dart';
import '../../../../../design_system/tokens/typography.dart';

import '../../../../core/widgets/custom_app_bar_widget.dart';
import '../../../../core/widgets/doc_file_row.dart';
import '../../../../core/widgets/main_button.dart';
import '../../../../core/widgets/year_wheel_picker.dart';

import '../../../../data/model/plantation/new_plantation_model.dart';
import '../../vm/detail_vm.dart';
import '../widgets/detail_dropdown_widget.dart';
import '../widgets/detail_text_fild_widget.dart';
import '../widgets/fruit_button.dart';
import '../widgets/images_upload_widget.dart';
import '../../../../core/utils/thousands_separator_input_formatter.dart';
import '../../../../core/utils/validation_utils.dart';
import '../../../home/view/pages/home_page.dart';
import '../../../google_map/sub_area_request.dart';
import '../widgets/sub_area_draw_row.dart';
import 'package:agro_employee_public/design_system/utils/responsive.dart';

final _decimal = decimalFormatter();
// m³ — 2 знака после запятой, как в edit.
final _volume = decimalFormatter(decimals: 2);

class DetailPage extends ConsumerStatefulWidget {
  final Map<String, dynamic> model;
  const DetailPage({super.key, required this.model});

  @override
  DetailPageState createState() => DetailPageState();
}

class DetailPageState extends ConsumerState<DetailPage>
    with WidgetsBindingObserver {
  bool _hasLoadedData = false;

  // Ключ поля с ошибкой (DetailVM.erroredField — и проверка формы, и
  // field-level ошибки бэка вроде {"land_type": [...]}) → GlobalKey для
  // автоскролла к нему.
  final Map<String, GlobalKey> _fieldKeys = {};
  GlobalKey _k(String field) => _fieldKeys.putIfAbsent(field, GlobalKey.new);

  void _scrollToErroredField(String? fieldName) {
    if (fieldName == null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final ctx = _fieldKeys[fieldName]?.currentContext;
      if (ctx == null || !ctx.mounted) return;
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
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive) {
      // Юзер сворачивает приложение / уходит фотографировать — сохраняем
      // черновик формы, чтобы не потерять его при kill процесса ОС.
      ref.read(detailVM).saveDraftSnapshot(ref);
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_hasLoadedData) return;
    _hasLoadedData = true;

    // GPS-точка пользователя. null — недоступна: фейковые координаты
    // не подставляем, сервер такие точки сохраняет как настоящие.
    Map<String, double>? userLocation;
    try {
      final location = widget.model["userLocation"] as Map<String, dynamic>?;
      if (location != null) {
        userLocation = {
          'latitude': (location['latitude'] as num).toDouble(),
          'longitude': (location['longitude'] as num).toDouble(),
        };
      }
    } catch (e) {
      debugPrint("DetailPage: Error parsing userLocation: $e");
      userLocation = null;
    }

    DateTime? collectedAt;
    final collectedAtRaw = widget.model["collectedAt"] as String?;
    if (collectedAtRaw != null) {
      collectedAt = DateTime.tryParse(collectedAtRaw);
    }

    final vm = ref.read(detailVM);
    final polygonArea = widget.model["polygonArea"] as double?;
    // Живой autoDispose-инстанс мог пережить прошлую плантацию (быстрая
    // навигация карта→forma→back→forma не всегда успевает пересоздать
    // provider) — сбрасываем форму перед заполнением новыми данными,
    // иначе поля вроде selectedFruit/switches тянутся из прошлой записи.
    // setValue только пишет поля (без notify) — сразу, для первого кадра.
    vm.setValue(
        id: widget.model["farmerId"] as int,
        coordinate: widget.model["coordinates"] as List<Coordinate>,
        userLocation: userLocation,
        polygonArea: polygonArea,
        collectedAt: collectedAt);
    // Сброс пишет в провайдеры свитчей и уведомляет слушателей — во время
    // build Riverpod это запрещает, поэтому после первого кадра.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      vm.resetForNewPlantation(ref);
      // Загружаем информацию о пользователе (isSpecialUser)
      vm.loadUserInfo();
      // Восстанавливаем черновик, если он есть для этого же фермера —
      // после setValue, чтобы farmerId уже был проставлен для сверки.
      vm.restoreDraftIfExists(ref).then((restored) {
        if (restored && mounted) {
          AppSnackBar.show(context,
              type: AppBannerType.info,
              message: vm.lostPhotoRecovered
                  ? "Saqlangan qoralama va oxirgi rasm tiklandi"
                  : "Saqlangan qoralama tiklandi");
        }
      });
    });
  }

  /// Назад с заполненной формой — только после подтверждения.
  Future<void> _onBack() async {
    final vm = ref.read(detailVM);
    // Идёт отправка: выход «без сохранения» соврал бы — запрос всё равно
    // создаст плантацию или встанет в очередь.
    if (vm.postLoading) return;
    if (vm.hasChanges(ref)) {
      final leave = await confirmFormAction(
        context,
        title: "Formadan çiqasizmi?",
        message: "Kiritilgan maʼlumotlar saqlanmaydi.",
        confirmLabel: "Çiqiş",
      );
      if (!leave) return;
      await vm.discardDraft();
    }
    if (mounted) Navigator.of(context).pop();
  }

  Future<void> _submit() async {
    final vm = ref.read(detailVM);
    FocusScope.of(context).unfocus();
    final validationMessage = vm.validateFields(ref);
    if (validationMessage != null) {
      // Ошибки уже под полями: тост их только закрыл бы (и кнопку
      // отправки). Скролл к первой, TalkBack слышит сводку.
      HapticFeedback.heavyImpact();
      revealSheetError(context, _fieldKeys[vm.erroredField],
          formErrorSummary(vm.errorCount(), validationMessage));
      return;
    }
    final ok = await vm.createPt(ref);
    if (!mounted) return;
    if (!ok) {
      HapticFeedback.heavyImpact();
      AppSnackBar.error(context,
          message: vm.errorMessage ?? "Xatolik yuz berdi");
      _scrollToErroredField(vm.erroredField);
      return;
    }
    HapticFeedback.lightImpact();
    if (vm.lastSubmitQueued) {
      AppSnackBar.show(
        context,
        type: AppBannerType.info,
        duration: const Duration(seconds: 6),
        message: "Internet yöq — maʼlumotlar navbatga qöyildi. Ulaniş "
            "tiklanganda avtomatik yuboriladi",
      );
    } else {
      AppSnackBar.success(context,
          message: "Plantatsiya muvaffaqiyatli yaratildi");
    }
    // Обновляем список плантаций на главной перед переходом
    try {
      ref.read(homePageVM).getPlantationsModel(isLoadMore: false);
    } catch (_) {}
    // Создание завершено — стек «карта → форма» больше не нужен.
    context.go('/');
  }

  /// Удаление с возможностью отменить из тоста.
  void _removeWithUndo(VoidCallback? undo, String message) {
    if (undo == null) return;
    AppSnackBar.show(
      context,
      message: message,
      actionLabel: "Qaytariş",
      onAction: undo,
    );
  }

  Future<void> _removeReservoir(
      TextEditingController c, VoidCallback remove) async {
    if (c.text.trim().isNotEmpty) {
      final ok = await confirmFormAction(
        context,
        title: "Suv havzasini öçiriş",
        message: "Kiritilgan hajm öçiriladi.",
        confirmLabel: "Öçiriş",
      );
      if (!ok) return;
    }
    remove();
  }

  /// Подпись ошибки под блоком без собственного поля ввода.
  Widget _errorLine(DetailVM vm, String field, {double indent = 0}) =>
      FormErrorText(vm.errorFor(field), indent: indent);

  Widget _reservoirFields({
    required DetailVM vm,
    required List<TextEditingController> controllers,
    required String keyPrefix,
    required void Function(int) remove,
    required VoidCallback add,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (int index = 0; index < controllers.length; index++) ...[
          Row(
            key: _k('${keyPrefix}_$index'),
            // Кнопка вровень с полем при любом размере шрифта подписи;
            // ошибка — под строкой, чтобы не сдвигать кнопку.
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: CustomTextFieldWithLabel(
                  label:
                      "Hajmi${controllers.length > 1 ? ' (${index + 1})' : ''}",
                  controller: controllers[index],
                  onTextChanged: (_) =>
                      vm.clearFieldError('${keyPrefix}_$index'),
                  hintText: "Masalan: 500",
                  suffixText: "m³",
                  hasError: vm.errorFor('${keyPrefix}_$index') != null,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  inputFormatters: [_volume],
                ),
              ),
              if (controllers.length > 1)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12, left: 4),
                  child: FormRemoveButton(
                    onPressed: () => _removeReservoir(
                        controllers[index], () => remove(index)),
                  ),
                ),
            ],
          ),
          _errorLine(vm, '${keyPrefix}_$index'),
        ],
        TextButton.icon(
          onPressed: add,
          icon: const Icon(Icons.add),
          label: const Text("Yana qöşiş"),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final detailVm = ref.watch(detailVM);
    final isTomchi = ref.watch(detailVm.switchTomchi);
    final isFertile = ref.watch(detailVm.switchIsFertile);
    final isSubsidiya = ref.watch(detailVm.switchSubsidiya);
    final isTrellis = ref.watch(detailVm.switchTrellis);
    final isTrellisBeton = ref.watch(detailVm.switchTrellisBeton);
    final isTrellisTemir = ref.watch(detailVm.switchTrellisTemir);
    final isReservoirs = ref.watch(detailVm.switchReservoir);
    final isReservoirsBeton = ref.watch(detailVm.switchReservoirsBeton);
    final isReservoirsQoplamali = ref.watch(detailVm.switchReservoirsQoplamali);
    final isInvestmentXorijiy = ref.watch(detailVm.switchInvestmentXorjiy);
    final isInvestmentMahalliy = ref.watch(detailVm.switchInvestmentMahhalliy);
    final c = context.colors;

    // Тип-зависимый выпадающий список (bog/uzumzor/issiqxona) — у всех один
    // ключ ошибки 'type_choice'.
    Widget typeChoice(String label, Map<int, String> items, int? value,
            void Function(int?) onChanged) =>
        DropdownWithLabel(
          key: _k('type_choice'),
          label: label,
          items: items,
          hint: "Tanlang",
          selectedValue: value,
          errorText: detailVm.errorFor('type_choice'),
          onChanged: onChanged,
          required: true,
        );

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _onBack();
      },
      child: Scaffold(
        resizeToAvoidBottomInset: true,
        backgroundColor: c.background,
        appBar: CustomAppBarWidget(
          title: "Maʼlumotlarni kiriting",
          canPop: true,
          onBackPressed: _onBack,
        ),
        body: Center(
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: Responsive.getMaxContentWidth(context),
            ),
            child: SingleChildScrollView(
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              padding: const EdgeInsets.all(AppSpacing.screenPadding),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  FormSection(children: [
                    Container(
                      key: _k('date'),
                      child: YearWheelPicker(
                        label: AppStrings.fieldGardenYear,
                        hint: "Yilni tanlang",
                        startYear: 1950,
                        selectedYear: detailVm.selectedDate?.year,
                        onYearSelected: (year) =>
                            detailVm.setSelectedDate(DateTime(year)),
                        errorText: detailVm.errorFor('date'),
                        required: true,
                      ),
                    ),
                    ExcludeSemantics(
                      child: FormFieldLabel("Plantatsiya turi",
                          key: _k('plantation_type'), required: true),
                    ),
                    // Три варианта — сегменты вместо выпадающего списка.
                    // Подпись — в каждом сегменте: TalkBack при касании
                    // читает «Plantatsiya turi, Boğ».
                    AppSegmentedControl<int>(
                      segments: AppLocalizedMaps.plantationTypes,
                      selected: detailVm.selectedPlantationType,
                      onChanged: detailVm.setPlantationType,
                      semanticLabel:
                          "Plantatsiya turi, ${AppStrings.requiredSuffix}",
                      hasError: detailVm.errorFor('plantation_type') != null,
                    ),
                    // Под капсулой 32 dp пустые 8 dp полосы 48 — ошибку
                    // поднимаем, чтобы не отрывалась от сегментов.
                    Transform.translate(
                      offset: const Offset(0, -AppSpacing.sm),
                      child: _errorLine(detailVm, 'plantation_type'),
                    ),
                    const SizedBox(height: AppSpacing.ms),
                    if (detailVm.selectedPlantationType == 1)
                      typeChoice("Boğ turi", AppLocalizedMaps.bogTypes,
                          detailVm.selectedBogType, detailVm.setBogType),
                    if (detailVm.selectedPlantationType == 1 &&
                        detailVm.selectedBogType == 1)
                      DropdownWithLabel(
                        key: _k('subtype'),
                        label: "Intensiv boğ turi",
                        required: true,
                        items: AppLocalizedMaps.bogSubtypes,
                        hint: "Tanlang",
                        selectedValue: detailVm.selectedBogSubtype,
                        errorText: detailVm.errorFor('subtype'),
                        onChanged: detailVm.setBogSubtype,
                      ),
                    // 2 = Uzumzor, 3 = Issiqxona (per setup.dart)
                    if (detailVm.selectedPlantationType == 3)
                      typeChoice(
                          "Issiqxona turi",
                          AppLocalizedMaps.issiqxonaTypes,
                          detailVm.selectedIssiqxonaType,
                          detailVm.setIssiqxonaType),
                    if (detailVm.selectedPlantationType == 2)
                      typeChoice("Uzumzor turi", AppLocalizedMaps.uzumTypes,
                          detailVm.selectedUzumType, detailVm.setUzumType),
                    DropdownWithLabel(
                      key: _k('land_type'),
                      label: "Yer turi",
                      required: true,
                      items: AppLocalizedMaps.yerTuri,
                      hint: "Tanlang",
                      selectedValue: detailVm.selectedYerType,
                      errorText: detailVm.errorFor('land_type'),
                      onChanged: (value) {
                        detailVm.setYerType(value);
                        detailVm.syncPhotoSlots(ref);
                      },
                    ),
                  ]),
                  FormSection(children: [
                    ProductivityIndicator(
                      value: detailVm.unumdorlikValue,
                      onChanged: detailVm.setUnumdorlikValue,
                    ),
                    CustomTextFieldWithLabel(
                      key: _k('not_usable_area'),
                      controller: detailVm.notUsableArea,
                      onTextChanged: detailVm.setNotUsableArea,
                      hintText: "Masalan: 0,5",
                      label: "Foydalanişga yaroqsiz maydon",
                      required: true,
                      suffixText: "ga",
                      errorText: detailVm.errorFor('not_usable_area'),
                      readOnly: detailVm.hasSubArea(SubAreaKind.notUsable),
                      keyboardType:
                          const TextInputType.numberWithOptions(decimal: true),
                      inputFormatters: [_decimal],
                    ),
                    SubAreaDrawRow(form: detailVm, kind: SubAreaKind.notUsable),
                    CustomTextFieldWithLabel(
                      key: _k('empty_area'),
                      controller: detailVm.emptyArea,
                      onTextChanged: (_) => detailVm.setEmptyArea(ref),
                      hintText: "Masalan: 0,5",
                      label: "Oçiq maydon",
                      required: true,
                      suffixText: "ga",
                      errorText: detailVm.errorFor('empty_area'),
                      readOnly: detailVm.hasSubArea(SubAreaKind.empty),
                      keyboardType:
                          const TextInputType.numberWithOptions(decimal: true),
                      inputFormatters: [_decimal],
                    ),
                    SubAreaDrawRow(form: detailVm, kind: SubAreaKind.empty),
                  ]),
                  FormSection(
                      key: _k('deal'),
                      title: "Şartnoma va qaror hujjatlari",
                      children: [
                        CustomTextFieldWithLabel(
                          controller: detailVm.dealNumberController,
                          onTextChanged: (_) =>
                              detailVm.clearFieldError('deal'),
                          hintText: "Raqamni kiriting",
                          label: "Şartnoma raqami",
                          maxLength: 50,
                          textCapitalization: TextCapitalization.characters,
                          inputFormatters: [
                            FilteringTextInputFormatter.allow(
                                ValidationUtils.nameCharsetFormatter)
                          ],
                        ),
                        const FormFieldLabel("Şartnoma sanasi"),
                        CreatedTime(
                          selectedDate: detailVm.dealDate,
                          setSelectedDate: detailVm.setDealDate,
                          onClear: () => detailVm.setDealDate(null),
                          semanticLabel: "Şartnoma sanasi",
                        ),
                        DocFileRow(
                          label: "Şartnoma fayli (PDF)",
                          fileUrl: detailVm.dealFilePath,
                          isUploading: false,
                          errorText: detailVm.errorFor('deal'),
                          onClear: () => detailVm.clearDocFile(isDeal: true),
                          onTap: () async {
                            final error =
                                await detailVm.pickDocFile(isDeal: true);
                            if (error != null && context.mounted) {
                              AppSnackBar.error(context, message: error);
                            }
                          },
                        ),
                        // Линия на шаге формы: 12 над ней и 12 под ней.
                        Divider(
                          key: _k('resolution'),
                          height: 0.5,
                          thickness: 0.5,
                          color: c.cardDivider,
                        ),
                        const SizedBox(height: AppSpacing.ms),
                        CustomTextFieldWithLabel(
                          controller: detailVm.resolutionNumberController,
                          onTextChanged: (_) =>
                              detailVm.clearFieldError('resolution'),
                          hintText: "Raqamni kiriting",
                          label: "Qaror raqami",
                          maxLength: 50,
                          textCapitalization: TextCapitalization.characters,
                          inputFormatters: [
                            FilteringTextInputFormatter.allow(
                                ValidationUtils.nameCharsetFormatter)
                          ],
                        ),
                        const FormFieldLabel("Qaror sanasi"),
                        CreatedTime(
                          selectedDate: detailVm.resolutionDate,
                          setSelectedDate: detailVm.setResolutionDate,
                          onClear: () => detailVm.setResolutionDate(null),
                          semanticLabel: "Qaror sanasi",
                        ),
                        DocFileRow(
                          label: "Qaror fayli (PDF)",
                          fileUrl: detailVm.resolutionFilePath,
                          isUploading: false,
                          errorText: detailVm.errorFor('resolution'),
                          onClear: () => detailVm.clearDocFile(isDeal: false),
                          onTap: () async {
                            final error =
                                await detailVm.pickDocFile(isDeal: false);
                            if (error != null && context.mounted) {
                              AppSnackBar.error(context, message: error);
                            }
                          },
                        ),
                      ]),
                  FormSection(key: _k('kontur'), children: [
                    Row(
                      // Кнопка вровень с полем при любом размере шрифта
                      // подписи; ошибка — под строкой.
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Expanded(
                          child: CustomTextFieldWithLabel(
                            label: AppStrings.konturLabel,
                            required: true,
                            controller: detailVm.konturInputController,
                            onTextChanged: (_) =>
                                detailVm.clearFieldError('kontur'),
                            onSubmitted: (_) => detailVm.addKonturNumber(),
                            // С номером «done» оставляет клавиатуру для
                            // следующего контура, пустое поле — закрывает.
                            onEditingComplete: () {
                              if (detailVm.konturInputController.text
                                  .trim()
                                  .isEmpty) {
                                FocusScope.of(context).unfocus();
                              }
                            },
                            hintText: AppStrings.konturHint,
                            hasError: detailVm.errorFor('kontur') != null,
                            textInputAction: TextInputAction.done,
                            textCapitalization: TextCapitalization.characters,
                            maxLength: 20,
                            inputFormatters: [
                              FilteringTextInputFormatter.allow(
                                  RegExp(r'[0-9a-zA-Z]'))
                            ],
                          ),
                        ),
                        const SizedBox(width: AppSpacing.sm),
                        Padding(
                          padding: const EdgeInsets.only(bottom: 12),
                          child: FilledButton(
                            onPressed: detailVm.addKonturNumber,
                            style: FilledButton.styleFrom(
                              minimumSize: const Size(AppSpacing.minTouchTarget,
                                  AppSpacing.minTouchTarget),
                            ),
                            child: const Text("Qöşiş"),
                          ),
                        ),
                      ],
                    ),
                    _errorLine(detailVm, 'kontur'),
                    if (detailVm.konturNumbers.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: Wrap(
                          spacing: AppSpacing.sm,
                          runSpacing: AppSpacing.sm,
                          children: [
                            for (int i = 0;
                                i < detailVm.konturNumbers.length;
                                i++)
                              InputChip(
                                label: Text(
                                  detailVm.konturNumbers[i],
                                  style:
                                      AppTypography.secondary(context).copyWith(
                                    color: c.textPrimary,
                                    fontWeight: FontWeight.w500,
                                    fontFeatures: const [
                                      FontFeature.tabularFigures()
                                    ],
                                  ),
                                ),
                                onDeleted: () => detailVm.removeKonturAt(i),
                                deleteButtonTooltipMessage: "Öçiriş",
                                backgroundColor: formFieldFill(context),
                                side: BorderSide.none,
                                shape: const StadiumBorder(),
                                deleteIcon: Icon(
                                  Icons.cancel_rounded,
                                  size: 18,
                                  color: c.iconSecondary,
                                ),
                              ),
                          ],
                        ),
                      ),
                  ]),
                  FormGroupTitle(
                      key: _k('investment'),
                      "Investitsiya (kamida bittasi majburiy)"),
                  // Вровень с заголовком группы над карточками.
                  _errorLine(detailVm, 'investment', indent: formSectionInset),
                  // Связанные переключатели — одной карточкой с
                  // разделителями, как GroupedTile на других экранах.
                  FormSwitchGroup(children: [
                    CustomSwitchCard(
                      label: "Xorijiy investitsiya",
                      switchValue: isInvestmentXorijiy,
                      onChanged: (value) {
                        ref
                            .read(detailVm.switchInvestmentXorjiy.notifier)
                            .state = value;
                        detailVm.clearFieldError('investment');
                      },
                      childWidgets: [
                        CustomTextFieldWithLabel(
                          key: _k('investment_xorijiy'),
                          label: "Xorijiy investitsiya miqdori",
                          controller: detailVm.investmentXorijiyAmount,
                          onTextChanged: (_) =>
                              detailVm.clearFieldError('investment_xorijiy'),
                          hintText: "0",
                          suffixText: "\$",
                          errorText: detailVm.errorFor('investment_xorijiy'),
                          keyboardType: TextInputType.number,
                          inputFormatters: [ThousandsSeparatorInputFormatter()],
                          // 15 цифр + разделители: дальше int/double теряют
                          // точность.
                          maxLength: 19,
                        ),
                      ],
                    ),
                    CustomSwitchCard(
                      label: "Mahalliy investitsiya",
                      switchValue: isInvestmentMahalliy,
                      onChanged: (value) {
                        ref
                            .read(detailVm.switchInvestmentMahhalliy.notifier)
                            .state = value;
                        detailVm.clearFieldError('investment');
                      },
                      childWidgets: [
                        CustomTextFieldWithLabel(
                          key: _k('investment_mahalliy'),
                          label: "Mahalliy investitsiya miqdori",
                          controller: detailVm.investmentMahhalliyAmount,
                          onTextChanged: (_) =>
                              detailVm.clearFieldError('investment_mahalliy'),
                          hintText: "0",
                          suffixText: "söm",
                          errorText: detailVm.errorFor('investment_mahalliy'),
                          keyboardType: TextInputType.number,
                          inputFormatters: [ThousandsSeparatorInputFormatter()],
                          // 15 цифр + разделители: дальше int/double теряют
                          // точность.
                          maxLength: 19,
                        ),
                      ],
                    ),
                  ]),
                  const SizedBox(height: AppSpacing.md),
                  FormSwitchGroup(children: [
                    CustomSwitchCard(
                      label: "Tomçilab suğoriladimi?",
                      switchValue: isTomchi,
                      onChanged: (value) {
                        ref.read(detailVm.switchTomchi.notifier).state = value;
                        detailVm.syncPhotoSlots(ref);
                      },
                      childWidgets: [
                        BorderWidget(
                          children: [
                            CustomTextFieldWithLabel(
                              key: _k('tomchi_area'),
                              label: "Tomçilab suğoriladigan maydon",
                              controller: detailVm.tomchiSystemsArea,
                              onTextChanged: (_) =>
                                  detailVm.clearFieldError('tomchi_area'),
                              hintText: "0",
                              suffixText: "ga",
                              errorText: detailVm.errorFor('tomchi_area'),
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                      decimal: true),
                              inputFormatters: [_decimal],
                            ),
                            CustomTextFieldWithLabel(
                              key: _k('tomchi_count'),
                              label: "Tomçilab suğoriş tizimlari soni",
                              controller: detailVm.tomchiSystemsCount,
                              onTextChanged: (_) =>
                                  detailVm.clearFieldError('tomchi_count'),
                              hintText: "0",
                              suffixText: "ta",
                              errorText: detailVm.errorFor('tomchi_count'),
                              keyboardType: TextInputType.number,
                              inputFormatters: [
                                FilteringTextInputFormatter.digitsOnly
                              ],
                              maxLength: 6,
                            ),
                          ],
                        )
                      ],
                    ),
                    CustomSwitchCard(
                      key: _k('subsidy'),
                      label: "Subsidiya ajratilganmi?",
                      switchValue: isSubsidiya,
                      onChanged: (value) {
                        ref.read(detailVm.switchSubsidiya.notifier).state =
                            value;
                      },
                      childWidgets: [
                        const SubsidiyaButton(widget: AddSubsidiyaBottomShit()),
                        _errorLine(detailVm, 'subsidy'),
                        AddSubsidyList(
                          selectedList: detailVm.selectedSubsidy,
                          removeAt: (index) => _removeWithUndo(
                              detailVm.removeSubsidy(index),
                              "Subsidiya öçirildi"),
                        ),
                      ],
                    ),
                    CustomSwitchCard(
                      key: _k('trellis'),
                      label: "Şpaller örnatilganmi?",
                      switchValue: isTrellis,
                      onChanged: (value) {
                        ref.read(detailVm.switchTrellis.notifier).state = value;
                        detailVm.syncPhotoSlots(ref);
                        // Выключение ничего не стирает: в запрос поля и так
                        // идут только при включённом свитче.
                        detailVm.clearFieldError('trellis');
                      },
                      childWidgets: [
                        BorderWidget(
                          children: [
                            _errorLine(detailVm, 'trellis'),
                            CustomSwitchCard(
                              label: "Temir şpaller",
                              switchValue: isTrellisTemir,
                              onChanged: (value) {
                                ref
                                    .read(detailVm.switchTrellisTemir.notifier)
                                    .state = value;
                                detailVm.clearFieldError('trellis');
                              },
                              childWidgets: [
                                CustomTextFieldWithLabel(
                                  key: _k('trellis_temir_area'),
                                  label: "Temir şpaller örnatilgan maydon",
                                  controller:
                                      detailVm.trellisTemirInstalledArea,
                                  onTextChanged: (_) => detailVm
                                      .clearFieldError('trellis_temir_area'),
                                  hintText: "0",
                                  suffixText: "ga",
                                  errorText:
                                      detailVm.errorFor('trellis_temir_area'),
                                  keyboardType:
                                      const TextInputType.numberWithOptions(
                                          decimal: true),
                                  inputFormatters: [_decimal],
                                ),
                                CustomTextFieldWithLabel(
                                  key: _k('trellis_temir_count'),
                                  label: "Örnatilgan temir şpaller soni",
                                  controller: detailVm.trellisTemirCount,
                                  onTextChanged: (_) => detailVm
                                      .clearFieldError('trellis_temir_count'),
                                  hintText: "0",
                                  suffixText: "ta",
                                  errorText:
                                      detailVm.errorFor('trellis_temir_count'),
                                  keyboardType: TextInputType.number,
                                  inputFormatters: [
                                    FilteringTextInputFormatter.digitsOnly
                                  ],
                                  maxLength: 6,
                                ),
                              ],
                            ),
                            CustomSwitchCard(
                              label: "Beton şpaller",
                              switchValue: isTrellisBeton,
                              onChanged: (value) {
                                ref
                                    .read(detailVm.switchTrellisBeton.notifier)
                                    .state = value;
                                detailVm.clearFieldError('trellis');
                              },
                              childWidgets: [
                                CustomTextFieldWithLabel(
                                  key: _k('trellis_beton_area'),
                                  label: "Beton şpaller örnatilgan maydon",
                                  controller:
                                      detailVm.trellisBetonInstalledArea,
                                  onTextChanged: (_) => detailVm
                                      .clearFieldError('trellis_beton_area'),
                                  hintText: "0",
                                  suffixText: "ga",
                                  errorText:
                                      detailVm.errorFor('trellis_beton_area'),
                                  keyboardType:
                                      const TextInputType.numberWithOptions(
                                          decimal: true),
                                  inputFormatters: [_decimal],
                                ),
                                CustomTextFieldWithLabel(
                                  key: _k('trellis_beton_count'),
                                  label: "Örnatilgan beton şpaller soni",
                                  controller: detailVm.trellisBetonCount,
                                  onTextChanged: (_) => detailVm
                                      .clearFieldError('trellis_beton_count'),
                                  hintText: "0",
                                  suffixText: "ta",
                                  errorText:
                                      detailVm.errorFor('trellis_beton_count'),
                                  keyboardType: TextInputType.number,
                                  inputFormatters: [
                                    FilteringTextInputFormatter.digitsOnly
                                  ],
                                  maxLength: 6,
                                ),
                              ],
                            ),
                          ],
                        )
                      ],
                    ),
                    CustomSwitchCard(
                      key: _k('reservoir'),
                      label: "Suv havzasi bormi?",
                      switchValue: isReservoirs,
                      onChanged: (value) {
                        ref.read(detailVm.switchReservoir.notifier).state =
                            value;
                        detailVm.syncPhotoSlots(ref);
                        detailVm.clearFieldError('reservoir');
                      },
                      childWidgets: [
                        BorderWidget(children: [
                          _errorLine(detailVm, 'reservoir'),
                          CustomSwitchCard(
                            label: "Betonli suv havzasi",
                            switchValue: isReservoirsBeton,
                            onChanged: (value) {
                              ref
                                  .read(detailVm.switchReservoirsBeton.notifier)
                                  .state = value;
                              detailVm.clearFieldError('reservoir');
                              if (value &&
                                  detailVm.reservoirsBetonliVolumes.isEmpty) {
                                detailVm.initializeReservoirs();
                              }
                            },
                            childWidgets: [
                              if (isReservoirsBeton)
                                _reservoirFields(
                                  vm: detailVm,
                                  controllers:
                                      detailVm.reservoirsBetonliVolumes,
                                  keyPrefix: 'reservoir_beton',
                                  remove: detailVm.removeBetonReservoir,
                                  add: detailVm.addBetonReservoir,
                                ),
                            ],
                          ),
                          CustomSwitchCard(
                            label: "Qoplamali suv havzasi",
                            switchValue: isReservoirsQoplamali,
                            onChanged: (value) {
                              ref
                                  .read(detailVm
                                      .switchReservoirsQoplamali.notifier)
                                  .state = value;
                              detailVm.clearFieldError('reservoir');
                              if (value &&
                                  detailVm.reservoirsQoplamaliVolumes.isEmpty) {
                                detailVm.initializeReservoirs();
                              }
                            },
                            childWidgets: [
                              if (isReservoirsQoplamali)
                                _reservoirFields(
                                  vm: detailVm,
                                  controllers:
                                      detailVm.reservoirsQoplamaliVolumes,
                                  keyPrefix: 'reservoir_qoplamali',
                                  remove: detailVm.removeQoplamaliReservoir,
                                  add: detailVm.addQoplamaliReservoir,
                                ),
                            ],
                          ),
                        ])
                      ],
                    ),
                    CustomSwitchCard(
                      label: "Unumdormi?",
                      switchValue: isFertile,
                      onChanged: (value) {
                        ref.read(detailVm.switchIsFertile.notifier).state =
                            value;
                      },
                    ),
                  ]),
                  const SizedBox(height: AppSpacing.md),
                  FormSection(
                    key: _k('fruit'),
                    padding: EdgeInsets.zero,
                    children: [
                      const FruitButton(),
                      // Секция без полей — вровень с текстом строки «добавить».
                      _errorLine(detailVm, 'fruit', indent: formSectionInset),
                      Padding(
                        padding: EdgeInsets.fromLTRB(
                            formSectionInset,
                            0,
                            formSectionInset,
                            detailVm.selectedDetails.isEmpty
                                ? 0
                                : formSectionInset),
                        child: AddFruitArea(
                          selectedDetails: detailVm.selectedDetails,
                          removeDetailAt: (index) => _removeWithUndo(
                              detailVm.removeDetailAt(index),
                              "Meva maydoni öçirildi"),
                          onEdit: (index) => editFruitArea(context, ref, index),
                        ),
                      ),
                    ],
                  ),
                  FormSection(
                      key: _k('photos'),
                      title: "Plantatsiya rasmlarini yuklang",
                      children: [
                        Builder(builder: (context) {
                          final requiredPhotos =
                              detailVm.calculateMinimumPhotosRequired(ref);
                          final base = requiredPhotos > 4 ? requiredPhotos : 4;
                          // Слоты: все фото, включая дополнительные, и всегда
                          // один пустой после последнего. Счётчик — только
                          // обязательные.
                          final filled = detailVm.requiredPhotoCount(ref);
                          final next = detailVm.lastPhotoSlot + 2;
                          final itemCount = base > next ? base : next;
                          final isComplete =
                              detailVm.firstMissingPhotoSlot(ref) == null;
                          final tone = isComplete
                              ? c.statusApprovedText
                              : c.statusPendingText;
                          // При ошибке её текст заменяет подсказку-счётчик.
                          final hasError = detailVm.errorFor('photos') != null;
                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              if (!hasError)
                                Row(
                                  children: [
                                    Icon(
                                      isComplete
                                          ? Icons.check_circle_rounded
                                          : Icons.info_outline_rounded,
                                      size: 20,
                                      color: tone,
                                    ),
                                    const SizedBox(width: AppSpacing.sm),
                                    Expanded(
                                      child: Text(
                                        isComplete
                                            ? 'Barça rasmlar yuklandi'
                                            : 'Kamida $requiredPhotos ta rasm yuklang ($filled/$requiredPhotos)',
                                        style: AppTypography.secondary(context)
                                            .copyWith(
                                          color: c.textSecondary,
                                          fontWeight: FontWeight.w500,
                                          fontFeatures: const [
                                            FontFeature.tabularFigures()
                                          ],
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              _errorLine(detailVm, 'photos'),
                              const SizedBox(height: AppSpacing.ms),
                              ImageUploadListWidget(
                                showImagePicker: detailVm.showImagePicker,
                                getImageFile: detailVm.getImageFile,
                                removeImage: detailVm.removeImage,
                                getPhotoDescription: (index) =>
                                    detailVm.getPhotoDescription(index, ref),
                                pickImageFromGallery:
                                    detailVm.pickImageFromGallery,
                                pickImageFromCamera:
                                    detailVm.pickImageFromCamera,
                                itemCount: itemCount,
                                isSpecialUser: detailVm.isSpecialUser,
                                errorSlot: hasError
                                    ? detailVm.firstMissingPhotoSlot(ref)
                                    : null,
                              ),
                              const SizedBox(height: AppSpacing.ms),
                            ],
                          );
                        }),
                      ]),
                  // Общая площадь и живая сверка с площадью полигона
                  FormSection(
                    key: _k('area'),
                    padding: const EdgeInsets.symmetric(
                        horizontal: 16, vertical: 14),
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              "Umumiy maydon",
                              style: AppTypography.bodyLarge(context)
                                  .copyWith(color: c.textPrimary),
                            ),
                          ),
                          Text(
                            formatHectares(detailVm.getTotalArea(ref)),
                            style: AppTypography.title(context).copyWith(
                              color: c.textPrimary,
                              fontFeatures: const [
                                FontFeature.tabularFigures()
                              ],
                            ),
                          ),
                        ],
                      ),
                      if (detailVm.polygonArea != null &&
                          detailVm.polygonArea! > 0)
                        Text(
                          "Poligon maydoni: ${formatHectares(detailVm.polygonArea!)}",
                          style: AppTypography.secondary(context)
                              .copyWith(color: c.textTertiary),
                        ),
                      if (detailVm.areaMismatchPercent(ref) case final diff?)
                        Padding(
                          padding: const EdgeInsets.only(top: AppSpacing.xs),
                          child: Text(
                            "Farq ${DetailVM.formatPercent(diff)}% — 15% dan oşmasligi kerak",
                            style: AppTypography.secondary(context)
                                .copyWith(color: c.statusPendingText),
                          ),
                        ),
                    ],
                  ),
                  FormSection(
                    children: [
                      MergeSemantics(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const FormFieldLabel("Izoh"),
                            TextField(
                              controller: detailVm.commentsController,
                              maxLines: 4,
                              maxLength: 1000,
                              textCapitalization: TextCapitalization.sentences,
                              keyboardType: TextInputType.multiline,
                              textInputAction: TextInputAction.newline,
                              inputFormatters: [
                                FilteringTextInputFormatter.allow(
                                    ValidationUtils.commentCharsetFormatter),
                              ],
                              style: AppTypography.input(context)
                                  .copyWith(color: c.textPrimary),
                              decoration: formInputDecoration(context,
                                  hintText:
                                      "Plantatsiya yaratilgaç izoh sifatida qöşiladi"),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  SafeArea(
                    top: false,
                    child: MainButton(
                      text: "Maʼlumotlarni yuboriş",
                      isLoading: detailVm.postLoading,
                      onTap: _submit,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
