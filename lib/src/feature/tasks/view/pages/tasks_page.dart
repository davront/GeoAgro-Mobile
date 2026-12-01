import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:go_router/go_router.dart';

import 'package:agro_employee_public/design_system/components/banners.dart';
import 'package:agro_employee_public/design_system/components/buttons.dart';
import 'package:agro_employee_public/design_system/tokens/adaptive_colors.dart';
import 'package:agro_employee_public/design_system/tokens/motion.dart';
import 'package:agro_employee_public/design_system/tokens/radii.dart';
import 'package:agro_employee_public/design_system/tokens/spacing.dart';
import 'package:agro_employee_public/design_system/tokens/typography.dart';
import 'package:agro_employee_public/design_system/utils/responsive.dart';

import '../../../../../localization/app_strings.dart';
import '../../../../core/routes/app_route_names.dart';
import '../../../../core/widgets/custom_app_bar_widget.dart';
import '../../../../core/widgets/empty_state_widget.dart';
import '../../../../core/widgets/error_state_widget.dart';
import '../../../../data/model/task/task_status.dart';
import '../../../../data/repository/app_repository_impl.dart';
import '../../vm/tasks_vm.dart';
import '../widgets/section_ui.dart';
import '../widgets/task_card_widget.dart';

final tasksVM = ChangeNotifierProvider<TasksVm>((ref) {
  return TasksVm(AppRepositoryImpl());
});

/// Ошибка, когда на экране уже есть список (фильтр, обновление, «ещё»):
/// без тоста её не видно за старыми строками.
Future<void> _toastError(
    BuildContext context, TasksVm vm, Future<String?> request) async {
  final error = await request;
  if (error != null && vm.tasks.isNotEmpty && context.mounted) {
    AppSnackBar.error(context, message: error);
  }
}

class TasksPage extends ConsumerStatefulWidget {
  const TasksPage({super.key});

  @override
  ConsumerState<TasksPage> createState() => _TasksPageState();
}

class _TasksPageState extends ConsumerState<TasksPage> {
  late ScrollController _controller;

  /// Before the first load starts, show the skeleton, not the empty state.
  bool _kicked = false;

  @override
  void initState() {
    super.initState();
    _controller = ScrollController();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _kicked = true;
      final vm = ref.read(tasksVM);
      if (vm.tasks.isEmpty && !vm.isLoading) vm.load();
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final vm = ref.watch(tasksVM);

    return Scaffold(
      backgroundColor: context.colors.background,
      appBar: CustomAppBarWidget(
        title: AppStrings.tasks,
        canPop: false,
        actions: [
          if (vm.hasFilters)
            IconButton(
              tooltip: AppStrings.tasksClearFilter,
              onPressed: () => _toastError(context, vm, vm.clearFilters()),
              icon: const Icon(Icons.filter_alt_off_outlined),
            ),
        ],
      ),
      body: Column(
        children: [
          _FiltersBar(vm: vm),
          // Фильтр сменили при списке на экране: строки старые, пока не
          // придёт ответ — без полоски кажется, что фильтр не сработал.
          SizedBox(
            height: 2,
            child: vm.isFiltering && vm.tasks.isNotEmpty
                ? LinearProgressIndicator(
                    minHeight: 2,
                    color: context.colors.accent,
                    backgroundColor: Colors.transparent,
                  )
                : null,
          ),
          Expanded(child: _buildBody(vm)),
        ],
      ),
    );
  }

  Widget _buildBody(TasksVm vm) {
    final String state;
    final Widget child;
    if ((vm.isLoading || !_kicked) && vm.tasks.isEmpty) {
      state = 'loading';
      child = const _TasksSkeleton();
    } else if (vm.errorMessage != null && vm.tasks.isEmpty) {
      state = 'error';
      child = ErrorStateWidget(
        errorMessage: vm.errorMessage!,
        onTap: () => ref.read(tasksVM).refresh(),
      );
    } else {
      state = vm.tasks.isEmpty ? 'empty' : 'list';
      child = RefreshIndicator(
        onRefresh: () => _toastError(context, vm, vm.refresh()),
        color: context.colors.accent,
        backgroundColor: context.colors.surfaceVariant,
        child: vm.tasks.isEmpty
            ? LayoutBuilder(
                builder: (context, constraints) => SingleChildScrollView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  child: SizedBox(
                    height: constraints.maxHeight,
                    child: EmptyStateWidget(
                      message: vm.hasFilters
                          ? AppStrings.tasksEmptyFiltered
                          : AppStrings.tasksEmpty,
                      subMessage: AppStrings.pullToRefresh,
                      action: vm.hasFilters
                          ? AppButtonText(
                              text: AppStrings.tasksClearFilter,
                              onPressed: () =>
                                  _toastError(context, vm, vm.clearFilters()),
                            )
                          : null,
                    ),
                  ),
                ),
              )
            : _buildList(vm),
      );
    }

    return AnimatedSwitcher(
      duration: AppMotion.of(context, AppMotion.normal),
      child: KeyedSubtree(key: ValueKey(state), child: child),
    );
  }

  Widget _buildList(TasksVm vm) {
    final last = vm.tasks.length - 1;
    final r = Radius.circular(AppRadii.card);
    return Center(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: Responsive.getMaxContentWidth(context),
        ),
        // Фон карточки — один под всеми строками: строки дробной высоты
        // и разделитель 0,5 dp на стыках сглаживаются и давали тёмную
        // зазубрину в отступе слева.
        child: CustomScrollView(
          controller: _controller,
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            SliverPadding(
              padding: EdgeInsets.fromLTRB(
                AppSpacing.screenPadding,
                4.r,
                AppSpacing.screenPadding,
                vm.canLoadNext ? 8.r : 0,
              ),
              sliver: DecoratedSliver(
                decoration: BoxDecoration(
                  color: context.colors.surfaceVariant,
                  borderRadius: BorderRadius.all(r),
                ),
                sliver: SliverList.separated(
                  itemCount: vm.tasks.length,
                  separatorBuilder: (_, __) =>
                      const GroupedDivider(indent: AppSpacing.cardPadding),
                  itemBuilder: (context, index) {
                    // Без лесенки: строки и разделители — один блок, он
                    // появляется целиком вместе со списком.
                    final task = vm.tasks[index];
                    return TaskCardWidget(
                      key: ValueKey(task.id),
                      task: task,
                      borderRadius: BorderRadius.vertical(
                        top: index == 0 ? r : Radius.zero,
                        bottom: index == last ? r : Radius.zero,
                      ),
                      onTap: () => context.push(
                        "${AppRouteNames.home}${AppRouteNames.taskDetail}",
                        extra: task.id,
                      ),
                    );
                  },
                ),
              ),
            ),
            if (vm.canLoadNext)
              SliverPadding(
                padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.screenPadding),
                sliver: SliverToBoxAdapter(child: _LoadMoreButton(vm: vm)),
              ),
            SliverPadding(
              padding: EdgeInsets.only(
                  bottom: 16.r + MediaQuery.paddingOf(context).bottom),
            ),
          ],
        ),
      ),
    );
  }
}

class _TasksSkeleton extends StatelessWidget {
  const _TasksSkeleton();

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
        physics: const NeverScrollableScrollPhysics(),
        padding: EdgeInsets.fromLTRB(
          AppSpacing.screenPadding,
          4.r,
          AppSpacing.screenPadding,
          16.r,
        ),
        child: GroupedSection(
          children: [
            for (var i = 0; i < 5; i++)
              Padding(
                padding: const EdgeInsets.all(AppSpacing.cardPadding),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SkeletonBar(width: i.isEven ? 220.r : 170.r, height: 16),
                    SizedBox(height: 10.r),
                    SkeletonBar(width: 80.r),
                    SizedBox(height: 8.r),
                    SkeletonBar(width: 190.r),
                  ],
                ),
              ),
          ],
        ),
      );
}

class _FiltersBar extends StatelessWidget {
  final TasksVm vm;

  const _FiltersBar({required this.vm});

  @override
  Widget build(BuildContext context) {
    final statusStats = vm.statusStats;
    final overallStats = vm.overallStats;
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: EdgeInsets.fromLTRB(
        AppSpacing.screenPadding,
        0,
        AppSpacing.screenPadding,
        4.r,
      ),
      child: Row(
        children: [
          for (final status in TaskStatus.values) ...[
            _FilterPill(
              label: status.label,
              count: statusStats?.countOf(status),
              selected: vm.statusFilter.contains(status),
              onTap: () => _toastError(context, vm, vm.toggleStatus(status)),
            ),
            SizedBox(width: 8.r),
          ],
          _FilterPill(
            label: AppStrings.taskOverdue,
            count: overallStats == null ? null : vm.overdueCount,
            icon: Icons.alarm_rounded,
            selected: vm.overdueOnly,
            onTap: () => _toastError(context, vm, vm.toggleOverdue()),
          ),
        ],
      ),
    );
  }
}

/// Capsule filter: grey fill, accent fill when on; the count rolls.
class _FilterPill extends StatelessWidget {
  final String label;
  final int? count;
  final IconData? icon;
  final bool selected;
  final VoidCallback onTap;

  const _FilterPill({
    required this.label,
    required this.count,
    required this.selected,
    required this.onTap,
    this.icon,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final fg = selected ? c.onAccent : c.textPrimary;
    final dim = selected ? c.onAccent : c.textSecondary;
    final style = AppTypography.secondary(context)
        .copyWith(fontWeight: FontWeight.w500, color: fg);
    // Капсула 36 dp, зона нажатия — вся полоса 48 dp.
    return Semantics(
      button: true,
      selected: selected,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () {
          HapticFeedback.selectionClick();
          onTap();
        },
        child: SizedBox(
          height: AppSpacing.minTouchTarget,
          child: Center(
            child: AnimatedContainer(
              duration: AppMotion.of(context, AppMotion.fast),
              curve: AppMotion.easeOut,
              height: 36,
              padding: EdgeInsets.symmetric(horizontal: 14.r),
              decoration: ShapeDecoration(
                shape: const StadiumBorder(),
                // Полоса лежит на фоне #F2F2F7 = fieldFill, поэтому highlight.
                color: selected ? c.accentFill : c.highlight,
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (icon != null) ...[
                    Icon(icon, size: 16, color: fg),
                    SizedBox(width: 6.r),
                  ],
                  Text(label, style: style),
                  if (count != null) ...[
                    SizedBox(width: 6.r),
                    TweenAnimationBuilder<double>(
                      tween: Tween(end: count!.toDouble()),
                      duration: AppMotion.of(context, AppMotion.normal),
                      curve: AppMotion.easeOut,
                      builder: (_, v, __) => Text(
                        '${v.round()}',
                        style:
                            style.copyWith(color: dim, fontFeatures: tabular),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _LoadMoreButton extends StatelessWidget {
  final TasksVm vm;

  const _LoadMoreButton({required this.vm});

  @override
  Widget build(BuildContext context) => Center(
        child: AppButtonText(
          text: AppStrings.tasksLoadMore,
          isLoading: vm.isFetchingMore,
          onPressed: () => _toastError(context, vm, vm.load(isLoadMore: true)),
        ),
      );
}
