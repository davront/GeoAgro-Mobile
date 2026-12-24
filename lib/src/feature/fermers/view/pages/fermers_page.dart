import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_staggered_grid_view/flutter_staggered_grid_view.dart';
import 'package:go_router/go_router.dart';

import 'package:agro_employee_public/src/core/routes/app_route_names.dart';
import 'package:agro_employee_public/src/core/widgets/custom_app_bar_widget.dart';
import 'package:agro_employee_public/src/core/widgets/empty_state_widget.dart';
import 'package:agro_employee_public/src/core/widgets/load_error_banner.dart';
import 'package:agro_employee_public/localization/app_strings.dart';
import 'package:agro_employee_public/design_system/components/banners.dart';
import 'package:agro_employee_public/design_system/tokens/adaptive_colors.dart';
import 'package:agro_employee_public/design_system/tokens/motion.dart';
import 'package:agro_employee_public/design_system/tokens/spacing.dart';
import 'package:agro_employee_public/src/data/model/farmer/farmer_list_model.dart';
import 'package:agro_employee_public/src/feature/fermers/vm/fermer_vm.dart';
import 'package:agro_employee_public/design_system/utils/responsive.dart';

import '../widgets/farmer_ui.dart';
import '../widgets/fermer_page_card_widget.dart';
import '../../../../core/utils/check_before_open.dart';
import '../../../../data/repository/app_repository_impl.dart';

final fermerPageVM = ChangeNotifierProvider<FermerVm>((ref) {
  return FermerVm();
});

class FermersPage extends ConsumerStatefulWidget {
  /// Выбор фермера для нарисованного контура: нажатие возвращает его id.
  final bool pickMode;

  const FermersPage({super.key, this.pickMode = false});

  @override
  ConsumerState<FermersPage> createState() => _FermersPageState();
}

class _FermersPageState extends ConsumerState<FermersPage> {
  final ScrollController _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
    // Один раз при открытии; повторно VM не грузит сама.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) ref.read(fermerPageVM).initialize();
    });
  }

  void _onScroll() {
    if (_scrollController.position.pixels >=
        _scrollController.position.maxScrollExtent - 200) {
      final vm = ref.read(fermerPageVM);
      if (vm.canLoad &&
          !vm.isFetchingMore &&
          !vm.isLoading &&
          vm.loadMoreError == null &&
          vm.searchResults == null) {
        vm.getFermers(isLoadMore: true);
      }
    }
  }

  @override
  void dispose() {
    _scrollController.removeListener(_onScroll);
    _scrollController.dispose();
    super.dispose();
  }

  void _onFarmerTap(FarmerModel farmer) {
    if (widget.pickMode) {
      if (farmer.id != null) context.pop(farmer.id);
      return;
    }
    // Плантацию теперь начинают с карты — здесь плантации фермера.
    // Проверяем самого фермера: список плантаций чужого отдаёт пустые 200.
    final id = farmer.id;
    if (id == null) return;
    pushIfLoaded<void>(context, Uri(
      path: "/${AppRouteNames.farmers}/${AppRouteNames.farmerPlantations}",
      queryParameters: {
        'id': '$id',
        if (farmer.inn != null) 'inn': '${farmer.inn}',
        'name': farmer.name ?? 'Fermer',
      },
    ).toString(), () => AppRepositoryImpl().getFarmerById(id));
  }

  Future<void> _openCreate() async {
    final result = await context.push<bool?>(
      "/${AppRouteNames.farmers}/${AppRouteNames.createFarmers}",
    );
    if (result == true && mounted) await _refresh();
  }

  /// Обновление при непустом списке: ошибка — тостом, данные остаются.
  Future<void> _refresh() async {
    final error = await ref.read(fermerPageVM).getFermers();
    if (error != null && mounted) {
      AppSnackBar.error(context, message: error);
    }
  }

  @override
  Widget build(BuildContext context) {
    final vm = ref.watch(fermerPageVM);
    final c = context.colors;
    final bottomInset = MediaQuery.of(context).padding.bottom;

    final String stateKey;
    final Widget? content;
    if (vm.isLoading) {
      stateKey = 'loading';
      content = const _SkeletonList();
    } else if (vm.searchResults != null) {
      stateKey = 'search';
      content = _SearchResultsList(vm: vm, onTap: _onFarmerTap);
    } else if (vm.fermersList.isEmpty) {
      // И при ошибке загрузки: причина — тостом, повтор — pull-to-refresh,
      // поиск по INN работает и без списка.
      stateKey = 'empty';
      content = EmptyStateWidget(
        icon: Icons.person_off_outlined,
        message: vm.errorMessage != null
            ? AppStrings.pullToRefresh
            : "Sizning hududingizda hali fermer yöq",
        subMessage: vm.errorMessage != null ? null : AppStrings.pullToRefresh,
        action: FilledButton(
          onPressed: _openCreate,
          child: const Text("Yangi fermer qöşiş"),
        ),
      );
    } else {
      // Длинный список — ленивым sliver'ом ниже, не внутри Column.
      stateKey = 'list';
      content = null;
    }
    const hPad = EdgeInsets.symmetric(horizontal: AppSpacing.screenPadding);
    final centered = stateKey == 'empty';

    return Scaffold(
      backgroundColor: c.background,
      appBar: CustomAppBarWidget(
        title: widget.pickMode ? AppStrings.nearbyPickFarmer : "Fermerlar",
        canPop: context.canPop(), // во вкладке «Fermerlar» кнопки назад нет
        actions: [
          IconButton(
            icon: const Icon(Icons.person_add_alt_1_rounded),
            color: c.accent,
            tooltip: "Yangi fermer qöşiş",
            onPressed: _openCreate,
          ),
          const SizedBox(width: AppSpacing.sm),
        ],
      ),
      body: LoadErrorBanner(
        source: vm,
        error: vm.errorMessage,
        child: RefreshIndicator(
          onRefresh: _refresh,
          color: c.accent,
          backgroundColor: c.surfaceVariant,
          child: CustomScrollView(
            controller: _scrollController,
            physics: const AlwaysScrollableScrollPhysics(),
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            slivers: [
              SliverPadding(
                padding: EdgeInsets.fromLTRB(AppSpacing.screenPadding, 8.r,
                    AppSpacing.screenPadding, 16.r),
                sliver: SliverToBoxAdapter(
                  child: FarmerSearchField(
                    controller: vm.searchInnController,
                    isSearching: vm.isSearching,
                    onSearch: vm.searchByInn,
                    onClear: vm.clearSearch,
                    onChanged: (value) =>
                        ref.read(fermerPageVM.notifier).onSearchChanged(value),
                    onSubmitted: (_) => vm.searchByInn(),
                    errorText: vm.searchErrorMessage,
                    hintText: "INN yoki ID",
                  ),
                ),
              ),
              // Пустое и ошибка — по центру оставшейся высоты, как
              // на остальных экранах.
              if (centered)
                SliverFillRemaining(
                  hasScrollBody: false,
                  child: Padding(
                    padding: EdgeInsets.only(bottom: bottomInset),
                    child:
                        KeyedSubtree(key: ValueKey(stateKey), child: content!),
                  ),
                )
              else ...[
                SliverPadding(
                  padding: hPad,
                  sliver: content == null
                      ? _FarmersList(vm: vm, onTap: _onFarmerTap)
                      : SliverToBoxAdapter(
                          child: AnimatedSwitcher(
                            duration: AppMotion.of(context, AppMotion.normal),
                            switchInCurve: AppMotion.easeOut,
                            layoutBuilder: (current, previous) => Stack(
                              alignment: Alignment.topCenter,
                              children: [
                                ...previous,
                                if (current != null) current
                              ],
                            ),
                            child: KeyedSubtree(
                              key: ValueKey(stateKey),
                              child: content,
                            ),
                          ),
                        ),
                ),
                SliverPadding(
                    padding: EdgeInsets.only(bottom: bottomInset + 24.r)),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _SkeletonList extends StatelessWidget {
  const _SkeletonList();

  @override
  Widget build(BuildContext context) {
    const nameWidths = [180.0, 150.0, 200.0, 160.0, 140.0, 190.0];
    return ExcludeSemantics(
      child: Column(
        children: [
          for (final w in nameWidths)
            Container(
              margin: EdgeInsets.only(bottom: 12.r),
              padding: EdgeInsets.all(16.r),
              decoration: farmerCardDecoration(context),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 44.r,
                    height: 44.r,
                    decoration: BoxDecoration(
                      color: context.colors.tintWash,
                      shape: BoxShape.circle,
                    ),
                  ),
                  SizedBox(width: 12.r),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      FarmerSkeletonBlock(width: w, height: 16),
                      SizedBox(height: 10.r),
                      Row(children: [
                        const FarmerSkeletonBlock(
                            width: 24, height: 10, tinted: true),
                        SizedBox(width: 6.r),
                        const FarmerSkeletonBlock(width: 100, height: 12),
                      ]),
                      SizedBox(height: 10.r),
                      FarmerSkeletonBlock(width: w * 0.8, height: 10),
                    ],
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _SearchResultsList extends StatelessWidget {
  final FermerVm vm;
  final ValueChanged<FarmerModel> onTap;

  const _SearchResultsList({required this.vm, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const FarmerSectionHeader("Qidiruv natijalari"),
        for (final (i, farmer) in (vm.searchResults ?? const []).indexed)
          FarmerStagger(
            index: i,
            child: Padding(
              padding: EdgeInsets.only(bottom: 12.r),
              child: FermerPageCardWidget(
                onPressed: () => onTap(farmer),
                fermerModel: farmer,
              ),
            ),
          ),
      ],
    );
  }
}

/// Список фермеров sliver'ом: строятся только видимые карточки.
class _FarmersList extends StatelessWidget {
  final FermerVm vm;
  final ValueChanged<FarmerModel> onTap;

  const _FarmersList({required this.vm, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final footer = vm.isFetchingMore
        ? Padding(
            padding: EdgeInsets.all(16.r),
            child: Center(
              child: CircularProgressIndicator(color: context.colors.accent),
            ),
          )
        : vm.loadMoreError != null
            ? FarmerLoadMoreError(
                message: vm.loadMoreError!,
                onRetry: () => vm.getFermers(isLoadMore: true),
              )
            : null;

    Widget card(int i) {
      final farmer = vm.fermersList[i];
      return FarmerStagger(
        key: ValueKey(farmer.id ?? -i - 1),
        index: i,
        child: FermerPageCardWidget(
          onPressed: () => onTap(farmer),
          fermerModel: farmer,
        ),
      );
    }

    final list = Responsive.isCompact(context)
        ? SliverList.builder(
            itemCount: vm.fermersList.length,
            itemBuilder: (context, i) => Padding(
              padding: EdgeInsets.only(bottom: 12.r),
              child: card(i),
            ),
          )
        : SliverMasonryGrid.count(
            crossAxisCount: Responsive.getGridColumns(context),
            mainAxisSpacing: 12.r,
            crossAxisSpacing: 12.r,
            childCount: vm.fermersList.length,
            itemBuilder: (context, i) => card(i),
          );

    return SliverMainAxisGroup(slivers: [
      list,
      if (footer != null) SliverToBoxAdapter(child: footer),
    ]);
  }
}
