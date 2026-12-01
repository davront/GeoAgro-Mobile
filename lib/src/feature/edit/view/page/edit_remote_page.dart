// Удалённое редактирование плантации — только административные поля,
// без GPS-проверки. См.
// docs/superpowers/specs/2026-08-13-remote-edit-design.md
//
// Не дублирует EditVM — читает/пишет тот же provider, что и EditPage.
// В дереве этого экрана физически нет виджетов для площади/типа
// земли/состава насаждений/фото/tomchi/шпалер/резервуаров — юзер не
// может их изменить отсюда, даже случайно.
import 'package:agro_employee_public/src/core/widgets/custom_app_bar_widget.dart';
import 'package:agro_employee_public/src/core/widgets/main_button.dart';
import 'package:agro_employee_public/src/core/widgets/year_wheel_picker.dart';
import 'package:agro_employee_public/src/feature/edit/vm/edit_vm.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lottie/lottie.dart';
import 'package:flutter/services.dart';
import '../../../../../localization/app_strings.dart';
import '../../../../core/storage/draft_store.dart';
import '../../../../core/widgets/error_state_widget.dart';
import '../../../../../design_system/components/banners.dart';
import 'package:agro_employee_public/design_system/tokens/adaptive_colors.dart';
import '../../../../../design_system/tokens/motion.dart';
import '../../../../../design_system/tokens/spacing.dart';
import '../../../../../design_system/tokens/typography.dart';
import '../../../detail_page/view/widgets/switch_card_widget.dart';
import '../../../detail_page/view/widgets/form_style.dart';
import '../../../home/view/pages/home_page.dart' show homePageVM;
import '../widget/edit_dialogs.dart';
import 'edit_page.dart'
    show
        EditCommentField,
        EditDocumentsSection,
        EditInvestmentCards,
        EditKonturChips,
        EditKonturInput,
        EditSubsidyCard;
import 'package:agro_employee_public/design_system/utils/responsive.dart';

class EditRemotePage extends ConsumerStatefulWidget {
  final int id;
  const EditRemotePage({super.key, required this.id});

  @override
  ConsumerState<EditRemotePage> createState() => _EditRemotePageState();
}

class _EditRemotePageState extends ConsumerState<EditRemotePage>
    with WidgetsBindingObserver {
  bool _hasLoadedData = false;
  // Экран уже закрывается — черновик при сворачивании не пишем.
  bool _closing = false;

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

  // Черновик — как на joyida-экране: ОС может выгрузить приложение, пока
  // открыт выбор PDF.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (_closing) return;
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive) {
      ref.read(editVm).saveDraftSnapshot(ref, widget.id, remote: true);
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // getPlantationDetail перезагружает EditVM детали заново при каждом
    // открытии — если юзер до этого сохранил на joyida-экране того же id,
    // remote-экран не унаследует stale state, а подтянет свежее.
    if (!_hasLoadedData) {
      _hasLoadedData = true;
      WidgetsBinding.instance.addPostFrameCallback((_) => _load());
    }
  }

  Future<void> _load() async {
    final vm = ref.read(editVm);
    await vm.getPlantationDetail(ref, widget.id);
    if (!mounted ||
        !await vm.restoreDraft(ref, widget.id, remote: true) ||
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

  final Map<String, GlobalKey> _fieldKeys = {
    for (final f in const [
      'garden_established_year',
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
      'subsidies',
    ])
      f: GlobalKey(),
  };

  void _scrollToErroredField(String? fieldName) {
    final ctx = _fieldKeys[fieldName]?.currentContext;
    if (ctx == null) return;
    Scrollable.ensureVisible(
      ctx,
      duration: AppMotion.of(context, AppMotion.page),
      curve: AppMotion.easeOut,
      alignment: 0.2,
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
    if (!edit.isLoading && edit.loadError == null) {
      edit.clearDraftIfOwn(widget.id, remote: true);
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

    final ok = await edit.editPlantationRemote(ref, widget.id);
    if (!mounted) return;
    if (!ok) {
      HapticFeedback.heavyImpact();
      AppSnackBar.error(context,
          message: edit.errorMessage ?? "Saqlaşda xatolik yuz berdi");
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

  Future<void> _pickDoc(EditVM edit, {required bool isDeal}) async {
    final error = await edit.pickDocFile(isDeal: isDeal);
    if (error != null && mounted) AppSnackBar.error(context, message: error);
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
    const title = "Tahrirlaş (masofadan)";

    if (edit.isLoading) {
      return Scaffold(
        backgroundColor: context.colors.background,
        appBar: CustomAppBarWidget(
            title: "Maʼlumotlar yuklanmoqda…",
            canPop: true,
            onBackPressed: _leave),
        body: Center(
          child: Lottie.asset(
            'assets/lotties/search.json',
            width: 200,
            height: 200,
            fit: BoxFit.contain,
            animate: !MediaQuery.disableAnimationsOf(context),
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

    return Scaffold(
      backgroundColor: context.colors.background,
      resizeToAvoidBottomInset: true,
      appBar:
          CustomAppBarWidget(title: title, canPop: true, onBackPressed: _leave),
      body: Center(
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
                FormSection(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(Icons.info_rounded,
                            size: 22, color: context.colors.textTertiary),
                        const SizedBox(width: AppSpacing.ms),
                        Expanded(
                          child: Text(
                            "Bu ekranda faqat maʼmuriy maʼlumotlar (subsidiya, "
                            "investitsiya, hujjatlar) tahrirlanadi. Maydon, tur, "
                            "rasmlar — joyida turib tahrirlaş orqali özgartiriladi.",
                            style: AppTypography.bodyMedium(context)
                                .copyWith(color: context.colors.textSecondary),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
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
                      onAdd: () {
                        final error = edit.addKonturNumber();
                        if (error != null) {
                          AppSnackBar.warning(context, message: error);
                        }
                      },
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    EditKonturChips(edit: edit),
                    const SizedBox(height: AppSpacing.ms),
                  ],
                ),
                EditInvestmentCards(edit: edit, fieldKeys: _fieldKeys),
                const SizedBox(height: AppSpacing.md),
                EditSubsidyCard(edit: edit, fieldKeys: _fieldKeys),
                const SizedBox(height: AppSpacing.md),
                CustomSwitchCard(
                  label: "Unumdormi?",
                  switchValue: ref.watch(switchIsFertile),
                  onChanged: (value) {
                    ref.read(switchIsFertile.notifier).state = value;
                  },
                ),
                const SizedBox(height: AppSpacing.lg),
                EditCommentField(edit: edit),
                const SizedBox(height: AppSpacing.sm),
                MainButton(
                  text: "Özgarişlarni saqlaş",
                  isLoading: edit.isBusy,
                  onTap: _save,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
