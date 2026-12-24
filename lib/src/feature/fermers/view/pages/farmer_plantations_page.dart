import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_staggered_grid_view/flutter_staggered_grid_view.dart';

import '../../../../core/widgets/custom_app_bar_widget.dart';
import '../../../../core/widgets/error_state_widget.dart';
import '../../../../core/routes/app_route_names.dart';
import '../widgets/farmer_plantation_card.dart';
import '../widgets/farmer_ui.dart';
import '../../vm/farmer_plantations_vm.dart';
import 'package:agro_employee_public/design_system/components/banners.dart';
import 'package:agro_employee_public/design_system/tokens/adaptive_colors.dart';
import 'package:agro_employee_public/design_system/tokens/motion.dart';
import 'package:agro_employee_public/design_system/tokens/spacing.dart';
import 'package:agro_employee_public/design_system/tokens/typography.dart';
import 'package:agro_employee_public/design_system/utils/responsive.dart';
import '../../../../core/utils/check_before_open.dart';

final farmerPlantationsVm =
    ChangeNotifierProvider.autoDispose<FarmerPlantationsVm>((ref) {
  return FarmerPlantationsVm();
});

class FarmerPlantationsPage extends ConsumerStatefulWidget {
  final int farmerId;
  final String farmerName;

  const FarmerPlantationsPage({
    super.key,
    required this.farmerId,
    required this.farmerName,
  });

  @override
  ConsumerState<FarmerPlantationsPage> createState() =>
      _FarmerPlantationsPageState();
}

class _FarmerPlantationsPageState extends ConsumerState<FarmerPlantationsPage> {
  @override
  void initState() {
    super.initState();
    // Load farmer plantations when page initializes
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      ref.read(farmerPlantationsVm.notifier).getFarmerPlantations(
            farmerId: widget.farmerId,
          );
    });
  }

  void _reload() => ref
      .read(farmerPlantationsVm.notifier)
      .getFarmerPlantations(farmerId: widget.farmerId);

  /// Жест обновления и возврат с карточки: список остаётся, ошибка — тостом.
  Future<void> _refresh() async {
    final error = await ref
        .read(farmerPlantationsVm.notifier)
        .getFarmerPlantations(farmerId: widget.farmerId, silent: true);
    if (error != null && mounted) AppSnackBar.error(context, message: error);
  }

  Future<void> _openPlantation(int id) async {
    if (id <= 0) return;
    // push, не go: «назад» возвращает к списку плантаций фермера.
    // На карточке могли сменить статус или площадь. Если догружено больше
    // страницы — не перечитываем: список сжался бы до первой. Не открыли
    // (нет доступа, сеть) — тоже: второй тост перекрыл бы причину.
    await pushPlantation<void>(context, AppRouteNames.plantationView, id,
        onClosed: () {
      if (mounted && !ref.read(farmerPlantationsVm).loadedMore) _refresh();
    });
  }

  @override
  Widget build(BuildContext context) {
    final vm = ref.watch(farmerPlantationsVm);
    final c = context.colors;
    final bottomInset = MediaQuery.of(context).padding.bottom;
    const hPad = EdgeInsets.symmetric(horizontal: AppSpacing.screenPadding);

    final List<Widget> content;
    if (vm.isLoading) {
      content = [
        SliverPadding(
          padding: hPad,
          sliver: SliverList.list(children: [
            for (var i = 0; i < 3; i++) const _PlantationSkeleton(),
          ]),
        ),
      ];
    } else if (vm.errorMessage != null) {
      content = [
        SliverFillRemaining(
          hasScrollBody: false,
          child: ErrorStateWidget(
            errorMessage: vm.errorMessage ?? "Kutilmagan xatolik",
            onTap: _reload,
          ),
        ),
      ];
    } else if (vm.plantations.isEmpty) {
      content = [
        SliverFillRemaining(
          hasScrollBody: false,
          child: Padding(
            padding: EdgeInsets.only(top: 48.r),
            child: Column(
              children: [
                Icon(Icons.agriculture_outlined,
                    size: 56.r, color: c.textTertiary),
                SizedBox(height: 16.r),
                Text(
                  "Bu fermerda plantatsiya yöq",
                  textAlign: TextAlign.center,
                  style: AppTypography.bodyLarge(context)
                      .copyWith(color: c.textSecondary),
                ),
              ],
            ),
          ),
        ),
      ];
    } else if (Responsive.shouldShowSidebar(context)) {
      // Широкий экран — сетка, узкий — одна колонка.
      content = [
        SliverPadding(
          padding: hPad,
          sliver: SliverMasonryGrid.count(
            crossAxisCount: Responsive.getGridColumns(context),
            mainAxisSpacing: 12.r,
            crossAxisSpacing: 12.r,
            childCount: vm.plantations.length,
            itemBuilder: (context, index) {
              final plantation = vm.plantations[index];
              return FarmerStagger(
                index: index,
                child: FarmerPlantationCard(
                  plantation: plantation,
                  onTap: () => _openPlantation(plantation.id),
                ),
              );
            },
          ),
        ),
      ];
    } else {
      content = [
        SliverPadding(
          padding: hPad,
          sliver: SliverList(
            delegate: SliverChildBuilderDelegate(
              (context, index) {
                final plantation = vm.plantations[index];
                return FarmerStagger(
                  index: index,
                  child: Padding(
                    padding: EdgeInsets.only(bottom: 12.r),
                    child: FarmerPlantationCard(
                      plantation: plantation,
                      onTap: () => _openPlantation(plantation.id),
                    ),
                  ),
                );
              },
              childCount: vm.plantations.length,
            ),
          ),
        ),
      ];
    }

    final footer = vm.isLoadingMore
        ? Padding(
            padding: EdgeInsets.all(16.r),
            child: Center(child: CircularProgressIndicator(color: c.accent)),
          )
        : vm.loadMoreError != null
            ? FarmerLoadMoreError(
                message: vm.loadMoreError!,
                onRetry: vm.loadMore,
              )
            : null;

    return Scaffold(
      backgroundColor: c.background,
      appBar: const CustomAppBarWidget(
        title: "Fermer plantatsiyalari",
        canPop: true,
      ),
      body: RefreshIndicator(
        onRefresh: _refresh,
        color: c.accent,
        backgroundColor: c.surfaceVariant,
        // Ответ постраничный — догружаем, когда до конца меньше ~экрана.
        child: NotificationListener<ScrollNotification>(
          onNotification: (n) {
            if (n.depth == 0 &&
                n.metrics.extentAfter < 600 &&
                vm.loadMoreError == null) {
              vm.loadMore();
            }
            return false;
          },
          child: CustomScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            slivers: [
              SliverToBoxAdapter(
                child: _FarmerHeader(
                  farmerId: widget.farmerId,
                  name: widget.farmerName,
                  count: vm.isLoading || vm.errorMessage != null
                      ? null
                      : vm.count ?? vm.plantations.length,
                ),
              ),
              ...content,
              if (footer != null)
                SliverPadding(
                  padding: hPad,
                  sliver: SliverToBoxAdapter(child: footer),
                ),
              SliverPadding(
                  padding: EdgeInsets.only(bottom: bottomInset + 24.r)),
            ],
          ),
        ),
      ),
    );
  }
}

/// Шапка: аватар (Hero из списка статистики), имя, число плантаций.
class _FarmerHeader extends StatelessWidget {
  final int farmerId;
  final String name;
  final int? count;

  const _FarmerHeader({
    required this.farmerId,
    required this.name,
    required this.count,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final reduce = farmerReduceMotion(context);
    return Padding(
      padding: EdgeInsets.fromLTRB(
        AppSpacing.screenPadding,
        8.r,
        AppSpacing.screenPadding,
        24.r,
      ),
      child: Column(
        children: [
          FarmerAvatar(
            name: name,
            size: 84,
            heroTag: farmerId > 0 ? farmerAvatarHeroTag(farmerId) : null,
          ),
          SizedBox(height: 12.r),
          Text(
            name,
            textAlign: TextAlign.center,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: AppTypography.title(context)
                .copyWith(fontWeight: FontWeight.w700, color: c.textPrimary),
          ),
          SizedBox(height: 4.r),
          AnimatedSwitcher(
            duration: reduce ? Duration.zero : AppMotion.normal,
            child: count == null
                ? SizedBox(key: const ValueKey('none'), height: 20.r)
                : FarmerRollingNumber(
                    key: const ValueKey('count'),
                    value: count!.toDouble(),
                    format: (v) => "Jami ${farmerInt(v)} ta plantatsiya",
                    style: AppTypography.secondary(context)
                        .copyWith(color: c.textSecondary),
                  ),
          ),
        ],
      ),
    );
  }
}

class _PlantationSkeleton extends StatelessWidget {
  const _PlantationSkeleton();

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: Container(
        margin: EdgeInsets.only(bottom: 12.r),
        padding: const EdgeInsets.all(AppSpacing.cardPadding),
        decoration: farmerCardDecoration(context),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                FarmerSkeletonBlock(width: 90, height: 16),
                FarmerSkeletonBlock(width: 60, height: 16),
              ],
            ),
            SizedBox(height: 12.r),
            const FarmerSkeletonBlock(width: 160, height: 12),
            SizedBox(height: 10.r),
            const FarmerSkeletonBlock(width: 200, height: 10),
            SizedBox(height: 14.r),
            const FarmerSkeletonBlock(width: 110, height: 10, tinted: true),
          ],
        ),
      ),
    );
  }
}
