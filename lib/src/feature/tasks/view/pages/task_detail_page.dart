import 'package:agro_employee_public/src/core/utils/area_format.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:agro_employee_public/design_system/components/banners.dart';
import 'package:agro_employee_public/design_system/components/buttons.dart';
import 'package:agro_employee_public/design_system/tokens/motion.dart';
import 'package:agro_employee_public/design_system/tokens/typography.dart';
import 'package:agro_employee_public/design_system/tokens/adaptive_colors.dart';
import 'package:agro_employee_public/design_system/tokens/radii.dart';
import 'package:agro_employee_public/design_system/tokens/spacing.dart';
import 'package:agro_employee_public/design_system/utils/responsive.dart';

import '../../../../../localization/app_strings.dart';
import '../../../../core/routes/app_route_names.dart';
import '../../../../core/utils/date_utils.dart' as app_date;
import '../../../../core/widgets/custom_app_bar_widget.dart';
import '../../../../core/widgets/error_state_widget.dart';
import '../../../../core/widgets/main_button.dart';
import '../../../../data/model/task/task_models.dart';
import '../../../../data/model/task/task_status.dart';
import '../../../../data/repository/app_repository_impl.dart';
import '../../vm/task_detail_vm.dart';
import '../widgets/section_ui.dart';
import '../widgets/task_comment_sheet.dart';
import '../widgets/task_status_chip.dart';
import 'tasks_page.dart' show tasksVM;
import '../../../../core/utils/check_before_open.dart';
import 'package:agro_employee_public/src/core/widgets/gps_required_banner.dart';

final taskDetailVM =
    ChangeNotifierProvider.autoDispose.family<TaskDetailVm, int>((ref, id) {
  return TaskDetailVm(AppRepositoryImpl(), id);
});

class TaskDetailPage extends ConsumerStatefulWidget {
  final int taskId;

  const TaskDetailPage({super.key, required this.taskId});

  @override
  ConsumerState<TaskDetailPage> createState() => _TaskDetailPageState();
}

class _TaskDetailPageState extends ConsumerState<TaskDetailPage> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      ref.read(taskDetailVM(widget.taskId)).load();
    });
  }

  /// Текст комментария, который ещё не ушёл: проверка GPS/модерации могла
  /// не пройти — при следующем открытии шторка покажет его снова.
  String? _draft;

  Future<void> _run(TaskAction action) async {
    final vm = ref.read(taskDetailVM(widget.taskId));
    // До await: после ухода с экрана ref уже нельзя читать, а список
    // обновить нужно — сервер статус сменил.
    final tasks = ref.read(tasksVM);

    String? comment;
    if (action.commentRequired) {
      comment = await showTaskCommentSheet(context,
          action: action, initialText: _draft);
      _draft = comment;
      if (comment == null) return;
    }

    final result = await vm.apply(action, comment: comment);
    if (result.isOk) {
      _draft = null;
      final updated = vm.task;
      if (updated != null) tasks.applyUpdated(updated);
    }
    if (!mounted) return;

    if (result.ignored) return;

    if (result.errorMessage != null) {
      HapticFeedback.heavyImpact();
      AppSnackBar.error(context, message: result.errorMessage!);
      return;
    }

    HapticFeedback.lightImpact();
    AppSnackBar.success(context, message: AppStrings.taskStatusUpdated);
  }

  /// Обновление открытой карточки: ошибку показываем тостом, иначе её
  /// не видно за старыми данными.
  Future<void> _reload() async {
    final vm = ref.read(taskDetailVM(widget.taskId));
    final hadTask = vm.task != null;
    final error = await vm.load();
    if (error != null && hadTask && mounted) {
      AppSnackBar.error(context, message: error);
    }
  }

  Future<void> _openFile(String url) async {
    // Только https: по http файл можно подменить в пути. Сервер отдаёт
    // media как http:// — поднимаем до https, как в моделях плантаций.
    // Другие схемы не открываем.
    final uri = Uri.tryParse(url.startsWith('http://')
        ? url.replaceFirst('http://', 'https://')
        : url);
    final web = uri != null && uri.scheme == 'https';
    if (web &&
        await launchUrl(uri, mode: LaunchMode.externalApplication)
            .catchError((_) => false)) {
      return;
    }
    if (!mounted) return;
    AppSnackBar.error(context, message: AppStrings.taskFileOpenFailed);
  }

  /// Row the user tapped in the list: header shows at once while the
  /// detail loads.
  TaskListItem? _fromList() {
    for (final t in ref.read(tasksVM).tasks) {
      if (t.id == widget.taskId) return t;
    }
    return null;
  }

  late final TaskListItem? _seed = _fromList();

  @override
  Widget build(BuildContext context) {
    final vm = ref.watch(taskDetailVM(widget.taskId));
    final task = vm.task;
    final head = task ?? _seed;
    // Before the first load (post-frame) nothing is set yet: treat as loading.
    final loading = task == null && (vm.isLoading || vm.errorMessage == null);

    return Scaffold(
      backgroundColor: context.colors.background,
      appBar: CustomAppBarWidget(title: AppStrings.taskTitle, canPop: true),
      bottomNavigationBar: _ActionBar(
        actions: vm.availableActions,
        submitting: vm.submittingAction,
        onRun: _run,
      ),
      body: GpsRequiredBanner(child: Builder(
        builder: (context) {
          if (task == null && (!loading || head == null)) {
            return loading
                ? const Center(child: CircularProgressIndicator.adaptive())
                : ErrorStateWidget(
                    errorMessage: vm.errorMessage ?? AppStrings.taskNotFound,
                    onTap: () => ref.read(taskDetailVM(widget.taskId)).load(),
                  );
          }
          return Center(
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: Responsive.getMaxContentWidth(context),
              ),
              child: RefreshIndicator(
                onRefresh: _reload,
                color: context.colors.accent,
                backgroundColor: context.colors.surfaceVariant,
                child: ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: EdgeInsets.fromLTRB(
                    AppSpacing.screenPadding,
                    8.r,
                    AppSpacing.screenPadding,
                    24.r,
                  ),
                  children: [
                    _Header(task: head!),
                    SizedBox(height: 24.r),
                    AnimatedSwitcher(
                      duration: AppMotion.of(context, AppMotion.normal),
                      layoutBuilder: (current, previous) => Stack(
                        alignment: Alignment.topCenter,
                        children: [...previous, if (current != null) current],
                      ),
                      child: task == null
                          ? const _DetailSkeleton(key: ValueKey('skeleton'))
                          : _Sections(
                              key: const ValueKey('content'),
                              task: task,
                              onOpenFile: _openFile,
                              onEdited: _reload,
                            ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      )),
    );
  }
}

/// Executor actions pinned to the bottom: capsule "Topshirish", the others as
/// plain text buttons. Collapses away once the task leaves the executor.
class _ActionBar extends StatelessWidget {
  final List<TaskAction> actions;

  /// Действие в полёте: спиннер на его кнопке, остальные недоступны.
  final TaskAction? submitting;
  final ValueChanged<TaskAction> onRun;

  const _ActionBar({
    required this.actions,
    required this.submitting,
    required this.onRun,
  });

  /// Ширина каждой кнопки, чтобы подпись влезла в одну строку.
  List<double> _needs(BuildContext context) {
    final style = AppTypography.button(context);
    final scaler = MediaQuery.textScalerOf(context);
    return [
      for (final a in actions)
        () {
          final painter = TextPainter(
            text: TextSpan(text: a.label, style: style),
            textDirection: TextDirection.ltr,
            textScaler: scaler,
            maxLines: 1,
          )..layout();
          final need = painter.width + 2 * AppSpacing.buttonPaddingHorizontal;
          painter.dispose();
          return need;
        }(),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final busy = submitting != null;
    final gap = 8.r;
    Widget button(TaskAction action) => action == TaskAction.submit
        ? MainButton(
            text: action.label,
            isLoading: submitting == action,
            isEnabled: !busy || submitting == action,
            onTap: () => onRun(action),
          )
        : AppButtonText(
            text: action.label,
            isLoading: submitting == action,
            onPressed: busy ? null : () => onRun(action),
          );

    return AnimatedSize(
      duration: AppMotion.of(context, AppMotion.normal),
      curve: AppMotion.easeOut,
      alignment: Alignment.topCenter,
      child: actions.isEmpty
          ? const SafeArea(top: false, child: SizedBox(width: double.infinity))
          // Подложка с линией сверху: прокрутка уходит под панель, а не
          // обрывается о кнопки.
          : DecoratedBox(
              decoration: BoxDecoration(
                color: context.colors.background,
                border: Border(top: BorderSide(color: context.colors.divider)),
              ),
              child: SafeArea(
                top: false,
                child: Padding(
                  padding: EdgeInsets.fromLTRB(AppSpacing.screenPadding, 8.r,
                      AppSpacing.screenPadding, 12.r),
                  // Поровну в ряд, если каждая подпись влезает в свою
                  // половину; иначе в ряд по ширине подписей (крупный
                  // шрифт — панель не съедает экран двумя строками); не
                  // влезают и так — столбиком, чтобы не резать текст.
                  child: LayoutBuilder(builder: (context, constraints) {
                    final needs = _needs(context);
                    final free =
                        constraints.maxWidth - gap * (actions.length - 1);
                    final equal = needs.every((n) => n <= free / needs.length);
                    final packed = needs.fold(0.0, (a, b) => a + b) <= free;
                    return equal || packed
                        ? Row(
                            children: [
                              for (final (i, action) in actions.indexed) ...[
                                if (i > 0) SizedBox(width: gap),
                                Flexible(
                                  fit: FlexFit.tight,
                                  flex: equal ? 1 : needs[i].ceil(),
                                  child: button(action),
                                ),
                              ],
                            ],
                          )
                        : Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              for (final action in actions) ...[
                                if (action != actions.first)
                                  SizedBox(height: gap),
                                button(action),
                              ],
                            ],
                          );
                  }),
                ),
              ),
            ),
    );
  }
}

class _Header extends StatelessWidget {
  final TaskListItem task;

  const _Header({required this.task});

  @override
  Widget build(BuildContext context) {
    // Заголовок по краю карточек (screenPadding), текст в карточках —
    // на cardPadding внутри: два края, а не три.
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          header: true,
          child: Text(
            task.title,
            style: AppTypography.title(context)
                .copyWith(color: context.colors.textPrimary),
          ),
        ),
        SizedBox(height: 10.r),
        Wrap(
          spacing: 12.r,
          runSpacing: 6.r,
          children: [
            TaskStatusChip(status: task.status),
            if (task.isOverdue) const TaskOverdueChip(),
          ],
        ),
      ],
    );
  }
}

class _Sections extends StatelessWidget {
  final TaskDetail task;
  final ValueChanged<String> onOpenFile;
  final VoidCallback onEdited;

  const _Sections({
    super.key,
    required this.task,
    required this.onOpenFile,
    required this.onEdited,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final info = <Widget>[
      if (task.deadline != null)
        GroupedRow(
          title: AppStrings.taskDeadline,
          value: _dt(task.deadline!),
          valueNoWrap: true,
          valueColor: task.isOverdue ? c.statusRejectedText : null,
          valueWeight: task.isOverdue ? FontWeight.w600 : null,
        ),
      if (task.assigner != null)
        GroupedRow(
            title: AppStrings.taskAssignedBy,
            value: task.assigner!.displayName),
      if (task.district != null)
        GroupedRow(title: AppStrings.taskDistrict, value: task.district!.name),
      if (task.createdAt != null)
        GroupedRow(
            title: AppStrings.taskCreatedAt,
            value: _dt(task.createdAt!),
            valueNoWrap: true),
      if (task.startedAt != null)
        GroupedRow(
            title: AppStrings.taskStartedAt,
            value: _dt(task.startedAt!),
            valueNoWrap: true),
      if (task.completedAt != null)
        GroupedRow(
            title: AppStrings.taskCompletedAt,
            value: _dt(task.completedAt!),
            valueNoWrap: true),
      if (task.reviewedAt != null)
        GroupedRow(
            title: AppStrings.taskReviewedAt,
            value: _dt(task.reviewedAt!),
            valueNoWrap: true),
    ];

    // Возвращённая задача: причина — первой, исполнитель видит её сразу.
    final rejected = task.status == TaskStatus.rejected;
    final review = task.reviewComment == null
        ? null
        : GroupedSection(
            header: AppStrings.taskReviewComment,
            children: [
              _BodyText(task.reviewComment!,
                  color: rejected ? c.statusRejectedText : null),
            ],
          );

    final sections = <Widget>[
      if (rejected && review != null) review,
      if (task.description != null)
        GroupedSection(
          header: AppStrings.taskDescription,
          children: [_BodyText(task.description!)],
        ),
      if (info.isNotEmpty) GroupedSection(children: info),
      if (task.hasFile)
        GroupedSection(
          children: [
            GroupedRow(
              icon: Icons.attach_file_rounded,
              title: AppStrings.taskFile,
              trailing: AppButtonText(
                text: AppStrings.taskFileOpen,
                onPressed: () => onOpenFile(task.file!),
              ),
            ),
          ],
        ),
      if (task.plantation != null)
        _PlantationSection(plantation: task.plantation!, onEdited: onEdited),
      if (task.resultComment != null)
        GroupedSection(
          header: AppStrings.taskResultComment,
          children: [_BodyText(task.resultComment!)],
        ),
      if (!rejected && review != null) review,
    ];

    // Rows/sections that appear after a status change (Boshlangan,
    // Bajaruvchi izohi…) grow in instead of jumping.
    return AnimatedSize(
      duration: AppMotion.of(context, AppMotion.normal),
      curve: AppMotion.easeOut,
      alignment: Alignment.topCenter,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = 0; i < sections.length; i++) ...[
            if (i > 0) SizedBox(height: 24.r),
            StaggeredEntrance(index: i, child: sections[i]),
          ],
        ],
      ),
    );
  }
}

class _PlantationSection extends StatelessWidget {
  final TaskPlantationRef plantation;
  final VoidCallback? onEdited;

  const _PlantationSection({required this.plantation, this.onEdited});

  @override
  Widget build(BuildContext context) {
    final moderation = _moderationLabel(plantation.moderationStatus);
    final section = GroupedSection(
      header: AppStrings.taskPlantationNumber(plantation.id),
      children: [
        if (plantation.districtName != null)
          GroupedRow(
              title: AppStrings.taskDistrict, value: plantation.districtName!),
        if (plantation.totalArea != null)
          GroupedRow(
            title: AppStrings.taskPlantationArea,
            value: formatHectares(plantation.totalArea!),
          ),
        if (moderation != null)
          GroupedRow(
              title: AppStrings.taskPlantationModeration, value: moderation),
        GroupedRow(
          icon: Icons.edit_location_alt_outlined,
          title: AppStrings.taskEditOnSite,
          chevron: true,
          // Перечитываем задачу после правки — только если её открыли.
          onTap: () => pushPlantation<void>(
              context, AppRouteNames.editPage, plantation.id,
              onClosed: onEdited),
        ),
        GroupedRow(
          icon: Icons.map_outlined,
          title: AppStrings.mapViewPlantation,
          chevron: true,
          onTap: () => pushPlantation<void>(
              context, AppRouteNames.plantationView, plantation.id),
        ),
      ],
    );
    if (!plantation.isRejected) return section;
    // Пока плантация отклонена, задачу не сдать — это не подпись, а условие.
    final c = context.colors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        section,
        SizedBox(height: 8.r),
        Container(
          padding: EdgeInsets.all(12.r),
          decoration: BoxDecoration(
            color: c.statusRejectedText.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(AppRadii.input),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(Icons.error_outline_rounded,
                  size: 20, color: c.statusRejectedText),
              SizedBox(width: 8.r),
              Expanded(
                child: Text(
                  AppStrings.taskMustResubmitPlantation,
                  style: AppTypography.secondary(context)
                      .copyWith(color: c.textPrimary),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Статус модерации приходит кодом API; неизвестный код не показываем.
String? _moderationLabel(String? status) => switch (status) {
      'approved' => AppStrings.approved,
      'pending' => AppStrings.pending,
      'rejected' => AppStrings.rejected,
      _ => null,
    };

class _DetailSkeleton extends StatelessWidget {
  const _DetailSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    Widget row(double w) => Padding(
          padding: EdgeInsets.symmetric(
              horizontal: AppSpacing.cardPadding, vertical: 16.r),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [SkeletonBar(width: 90.r), SkeletonBar(width: w)],
          ),
        );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        GroupedSection(
          children: [
            Padding(
              padding: const EdgeInsets.all(AppSpacing.cardPadding),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SkeletonBar(width: 260.r),
                  SizedBox(height: 8.r),
                  SkeletonBar(width: 180.r),
                ],
              ),
            ),
          ],
        ),
        SizedBox(height: 24.r),
        GroupedSection(children: [row(120.r), row(90.r), row(110.r)]),
      ],
    );
  }
}

class _BodyText extends StatelessWidget {
  final String text;
  final Color? color;

  const _BodyText(this.text, {this.color});

  @override
  Widget build(BuildContext context) => Padding(
        padding: EdgeInsets.symmetric(
            horizontal: AppSpacing.cardPadding, vertical: 14.r),
        child: Text(
          text,
          style: AppTypography.bodyLarge(context)
              .copyWith(color: color ?? context.colors.textPrimary),
        ),
      );
}

String _dt(DateTime value) =>
    app_date.DateUtils.formatDateTime(value.toLocal());
