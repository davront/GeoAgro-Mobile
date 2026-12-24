import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_staggered_grid_view/flutter_staggered_grid_view.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/routes/app_route_names.dart';
import '../../../../core/widgets/custom_app_bar_widget.dart';
import '../../../../core/widgets/load_error_banner.dart';
import '../../../../data/model/farmer/district_area_stat_model.dart';
import '../../../../data/model/farmer/farmer_statistics_model.dart';
import '../../../../core/widgets/empty_state_widget.dart';
import '../../../../data/model/farmer/farmer_list_model.dart';
import '../../vm/farmers_statistics_vm.dart';
import 'package:agro_employee_public/design_system/components/banners.dart';
import 'package:agro_employee_public/design_system/tokens/adaptive_colors.dart';
import 'package:agro_employee_public/design_system/tokens/motion.dart';
import 'package:agro_employee_public/design_system/tokens/radii.dart';
import 'package:agro_employee_public/design_system/tokens/spacing.dart';
import 'package:agro_employee_public/design_system/tokens/typography.dart';
import 'package:agro_employee_public/design_system/utils/responsive.dart';
import '../../../../../localization/app_strings.dart';
import '../../../../core/utils/date_utils.dart' as app_date;
import '../../../../core/utils/network_utils.dart';
import '../../../../core/tools/uzbek_phone_formatter.dart';
import '../widgets/farmer_ui.dart';
import '../../../../core/utils/check_before_open.dart';
import '../../../../data/repository/app_repository_impl.dart';

final farmersStatisticsVM =
    ChangeNotifierProvider.autoDispose<FarmersStatisticsVm>((ref) {
  return FarmersStatisticsVm();
});

const _title = "Fermerlar kesimida statistika";

class FarmersStatisticsPage extends ConsumerStatefulWidget {
  const FarmersStatisticsPage({super.key});

  @override
  ConsumerState<FarmersStatisticsPage> createState() =>
      _FarmersStatisticsPageState();
}

class _FarmersStatisticsPageState extends ConsumerState<FarmersStatisticsPage> {
  @override
  void initState() {
    super.initState();
    // Инициализируем данные только при открытии страницы
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final vm = ref.read(farmersStatisticsVM);
      if (vm.statistics == null && !vm.isLoading) vm.initialize();
    });
  }

  /// Открыта отдельным маршрутом (/farmers/farmersStatistics) — с app bar и
  /// кнопкой назад; внутри вкладки «Statistika» — app bar как у других
  /// вкладок (заголовок по центру, без «назад»). Он же закрывает
  /// статус-бар: контент не уезжает под системные иконки.
  bool _isOwnRoute(BuildContext context) {
    try {
      return GoRouterState.of(context)
          .uri
          .path
          .endsWith(AppRouteNames.farmersStatistics);
    } catch (_) {
      return true;
    }
  }

  @override
  Widget build(BuildContext context) {
    final vm = ref.watch(farmersStatisticsVM);
    final isRoute = _isOwnRoute(context);

    return Scaffold(
      backgroundColor: context.colors.background,
      appBar: CustomAppBarWidget(
        title: isRoute ? _title : "Statistika",
        canPop: isRoute,
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          final error = await vm.refresh();
          if (error != null && context.mounted) {
            AppSnackBar.error(context, message: error);
          }
        },
        color: context.colors.accent,
        backgroundColor: context.colors.surfaceVariant,
        // Ошибка загрузки — тостом поверх пустого состояния; повтор —
        // pull-to-refresh. Ошибку тихого обновления показывает onRefresh.
        child: LoadErrorBanner(
          source: vm,
          error: vm.errorMessage,
          child: _BodyContent(vm: vm),
        ),
      ),
    );
  }
}

class _BodyContent extends StatelessWidget {
  final FarmersStatisticsVm vm;

  const _BodyContent({required this.vm});

  @override
  Widget build(BuildContext context) {
    final padding = MediaQuery.of(context).padding;
    final statistics = vm.statistics;

    final String key;
    final Widget content;
    if (vm.isLoading) {
      key = 'loading';
      content = const _StatsSkeleton();
    } else if (vm.searchResults != null) {
      key = 'search';
      content = _SearchResultsList(vm: vm);
    } else if (vm.errorMessage != null ||
        statistics == null ||
        statistics.isEmpty) {
      // После ошибки в statistics — выборка прежнего фильтра: не показываем.
      key = 'empty';
      final filtered = vm.hasActiveFilters;
      content = Column(
        children: [
          SizedBox(
            height: MediaQuery.of(context).size.height * 0.4,
            // После ошибки «не найдено» — неправда: причина в тосте.
            child: vm.errorMessage != null
                ? const EmptyStateWidget(message: AppStrings.pullToRefresh)
                : EmptyStateWidget(
                    subMessage: filtered
                        ? "Tanlangan filtrlar böyiça fermer yöq"
                        : "Maʼlumotlarni yangilaş uçun pastga torting",
                  ),
          ),
          if (filtered)
            TextButton.icon(
              onPressed: vm.resetFilters,
              icon: const Icon(Icons.filter_alt_off_outlined),
              label: const Text("Filtrlarni tozalaş"),
            ),
        ],
      );
    } else {
      key = 'stats';
      // Загружена не вся выборка: суммы по списку — нижняя граница («≥»).
      final partial = statistics.length < (vm.totalCount ?? 0);
      final showDistrict =
          vm.myDistrictStat != null || vm.isLoadingDistrictStat;
      content = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Без фильтров выборка = свой район: его точные итоги уже в
          // карточке района, общую не дублируем.
          if (vm.hasActiveFilters || !showDistrict) ...[
            _OverviewCard(
              statistics: statistics,
              totalFarmers: vm.totalCount,
              totals: vm.totals,
              partial: partial,
            ),
            SizedBox(height: 16.r),
          ],
          if (showDistrict) ...[
            _MyDistrictSection(
              stat: vm.myDistrictStat,
              isLoading: vm.isLoadingDistrictStat,
            ),
            SizedBox(height: 16.r),
          ],
          // Оговорка относится к плиткам ниже, а не к точным итогам.
          if (partial && vm.totals == null) ...[
            _PartialNote(loaded: statistics.length, total: vm.totalCount!),
            const SizedBox(height: AppSpacing.sm),
          ],
          _SummaryGrid(
              statistics: statistics, totals: vm.totals, partial: partial),
          SizedBox(height: 32.r),
        ],
      );
    }

    // Список приходит страницами — догружаем, когда до конца осталось
    // меньше ~экрана.
    return NotificationListener<ScrollNotification>(
      onNotification: (n) {
        // depth 0 — только сама страница, не горизонтальная лента фильтров.
        if (n.depth == 0 &&
            n.metrics.extentAfter < 600 &&
            vm.loadMoreError == null) {
          vm.loadMore();
        }
        return false;
      },
      child: CustomScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        slivers: [
          SliverPadding(
            padding: EdgeInsets.fromLTRB(
                AppSpacing.screenPadding, 8.r, AppSpacing.screenPadding, 0),
            sliver: SliverToBoxAdapter(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const _SearchSection(),
                  SizedBox(height: 12.r),
                  const _FiltersRow(),
                  SizedBox(height: 16.r),
                  AnimatedSwitcher(
                    duration: AppMotion.of(context, AppMotion.normal),
                    switchInCurve: AppMotion.easeOut,
                    layoutBuilder: (current, previous) => Stack(
                      alignment: Alignment.topCenter,
                      children: [...previous, if (current != null) current],
                    ),
                    child: KeyedSubtree(key: ValueKey(key), child: content),
                  ),
                ],
              ),
            ),
          ),
          // Список — ленивым sliver'ом: строятся только видимые карточки.
          if (key == 'stats')
            SliverPadding(
              padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.screenPadding),
              sliver: _FarmersList(vm: vm),
            ),
          SliverPadding(
              padding: EdgeInsets.only(bottom: padding.bottom + 24.r)),
        ],
      ),
    );
  }
}

// ─── Search ───────────────────────────────────────────────

class _SearchSection extends ConsumerWidget {
  const _SearchSection();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final vm = ref.watch(farmersStatisticsVM);
    return FarmerSearchField(
      controller: vm.searchInnController,
      isSearching: vm.isSearching,
      onSearch: vm.searchByInn,
      onClear: vm.clearSearch,
      onChanged: (value) =>
          ref.read(farmersStatisticsVM.notifier).onSearchChanged(value),
      onSubmitted: (_) => vm.searchByInn(),
      errorText: vm.searchErrorMessage,
    );
  }
}

// ─── Filters: compact capsule menus ───────────────────────

class _FiltersRow extends ConsumerWidget {
  const _FiltersRow();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final vm = ref.watch(farmersStatisticsVM);
    final notifier = ref.read(farmersStatisticsVM.notifier);
    final regions = AppLocalizedMaps.regions;
    final month = vm.plantedMonth;

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      clipBehavior: Clip.none,
      child: Row(
        children: [
          _FilterMenu(
            tooltip: "Holati",
            label: vm.selectedStatus == PlantationStatus.all
                ? "Holati"
                : vm.selectedStatus.labelUz,
            active: vm.selectedStatus != PlantationStatus.all,
            selectedKey: vm.selectedStatus.index,
            items: [
              for (final s in PlantationStatus.values) (s.index, s.labelUz),
            ],
            onSelected: (i) => notifier.setStatus(PlantationStatus.values[i]),
          ),
          SizedBox(width: 8.r),
          // По умолчанию — свой район: запроса «все регионы» у API нет.
          _FilterMenu(
            tooltip: "Viloyat",
            label: vm.isRegionFiltered
                ? regions[vm.regionId] ?? "Viloyat"
                : vm.myDistrictStat?.districtName ?? "Mening hududim",
            active: vm.isRegionFiltered,
            selectedKey: vm.isRegionFiltered ? vm.regionId ?? -1 : -1,
            items: [
              (-1, "Mening hududim"),
              for (final e in regions.entries) (e.key, e.value),
            ],
            onSelected: (k) => notifier.setRegion(k == -1 ? null : k),
          ),
          SizedBox(width: 8.r),
          _FilterMenu(
            tooltip: "Ekilgan oyi",
            label: month == null
                ? "Ekilgan oyi"
                : app_date.DateUtils.getMonthName(month),
            active: month != null,
            selectedKey: month ?? 0,
            items: [
              (0, "Barça oylar"),
              for (var m = 1; m <= 12; m++)
                // Старые зоны бэк перенёс с датой 1 января, поэтому в
                // январь попадают и зоны без указанного месяца.
                (
                  m,
                  m == 1
                      ? "Yanvar (oyi körsatilmaganlar ham)"
                      : app_date.DateUtils.getMonthName(m)
                ),
            ],
            onSelected: (k) => notifier.setPlantedMonth(k == 0 ? null : k),
          ),
        ],
      ),
    );
  }
}

/// Капсула-меню фильтра: по умолчанию — имя фильтра, после выбора — значение
/// акцентным цветом. Ключи — int, чтобы «Barcha…» (null) не путался с
/// закрытием меню.
class _FilterMenu extends StatelessWidget {
  final String tooltip;
  final String label;
  final bool active;
  final int selectedKey;
  final List<(int, String)> items;
  final ValueChanged<int> onSelected;

  const _FilterMenu({
    required this.tooltip,
    required this.label,
    required this.active,
    required this.selectedKey,
    required this.items,
    required this.onSelected,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    // Материал, радиус и положение меню — из popupMenuTheme.
    return PopupMenuButton<int>(
      tooltip: tooltip,
      initialValue: selectedKey,
      onSelected: (k) {
        if (k != selectedKey) HapticFeedback.selectionClick();
        onSelected(k);
      },
      itemBuilder: (context) => [
        for (final (k, text) in items)
          PopupMenuItem<int>(
            value: k,
            child: Row(
              children: [
                SizedBox(
                  width: 28.r,
                  child: k == selectedKey
                      ? Icon(Icons.check_rounded, size: 20.r, color: c.accent)
                      : null,
                ),
                Flexible(
                  child: Text(
                    text,
                    style: AppTypography.bodyLarge(context)
                        .copyWith(color: c.textPrimary),
                  ),
                ),
              ],
            ),
          ),
      ],
      // Видимая капсула 36, зона нажатия — вся полоса 48.
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: AppSpacing.minTouchTarget),
        child: Center(
          widthFactor: 1,
          child: Container(
            constraints: const BoxConstraints(minHeight: 36),
            alignment: Alignment.center,
            padding: const EdgeInsets.only(left: 14, right: 10),
            decoration: BoxDecoration(
              color: c.surfaceVariant,
              borderRadius: BorderRadius.circular(AppRadii.full),
            ),
            child: AnimatedSize(
              duration: AppMotion.of(context, AppMotion.normal),
              curve: AppMotion.easeOut,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    label,
                    maxLines: 1,
                    style: AppTypography.secondary(context).copyWith(
                      fontWeight: FontWeight.w500,
                      color: active ? c.accent : c.textPrimary,
                    ),
                  ),
                  SizedBox(width: 4.r),
                  Icon(Icons.keyboard_arrow_down_rounded,
                      size: 18.r, color: c.textTertiary),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// ─── Search results ───────────────────────────────────────

class _SearchResultsList extends StatelessWidget {
  final FarmersStatisticsVm vm;

  const _SearchResultsList({required this.vm});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final results = vm.searchResults;
    final header = FarmerSectionHeader(
      "Qidiruv natijalari",
      trailing: TextButton.icon(
        onPressed: vm.clearSearch,
        style: TextButton.styleFrom(
          foregroundColor: c.textSecondary,
          minimumSize:
              const Size(AppSpacing.minTouchTarget, AppSpacing.minTouchTarget),
        ),
        icon: Icon(Icons.close_rounded, size: 18.r),
        label: const Text("Tozalaş"),
      ),
    );

    // Пустой список VM не ставит: «не найдено» — ошибкой под полем.
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        header,
        for (final (i, farmer) in (results ?? const <FarmerModel>[]).indexed)
          FarmerStagger(
            index: i,
            child: Padding(
              padding: EdgeInsets.only(bottom: 12.r),
              child: _SearchResultCard(farmer: farmer),
            ),
          ),
      ],
    );
  }
}

void _openFarmerPlantations(
    BuildContext context, int? id, int? inn, String? name) {
  if (id == null) return;
  // Проверяем самого фермера: список плантаций чужого отдаёт пустые 200.
  pushIfLoaded<void>(context, Uri(
    path: "/${AppRouteNames.farmers}/${AppRouteNames.farmerPlantations}",
    queryParameters: {
      'id': '$id',
      // Только настоящий INN — не ID под его видом.
      if (inn != null) 'inn': '$inn',
      'name': name ?? 'Fermer',
    },
  ).toString(), () => AppRepositoryImpl().getFarmerById(id));
}

class _SearchResultCard extends StatelessWidget {
  final FarmerModel farmer;

  const _SearchResultCard({required this.farmer});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    Widget line(IconData icon, String text) => Padding(
          padding: EdgeInsets.only(top: 6.r),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(icon, size: 18.r, color: c.textTertiary),
              SizedBox(width: 8.r),
              Expanded(
                child: Text(
                  text,
                  style: AppTypography.secondary(context)
                      .copyWith(color: c.textSecondary),
                ),
              ),
            ],
          ),
        );

    final phone = farmer.phoneNumber ?? '';
    final local = NetworkUtils.stripCountryCode(phone);
    final address = farmer.address ?? '';
    final createdBy = farmer.createdBy;
    return FarmerPressable(
      // Имя уже в тексте карточки.
      tapHint: "plantatsiyalarni köriş",
      onTap: () =>
          _openFarmerPlantations(context, farmer.id, farmer.inn, farmer.name),
      child: Container(
        padding: const EdgeInsets.all(AppSpacing.md),
        decoration: farmerCardDecoration(context),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _FarmerTitleRow(
              id: farmer.id,
              name: farmer.name,
              inn: farmer.inn,
            ),
            if (phone.isNotEmpty || address.isNotEmpty || createdBy != null)
              SizedBox(height: 6.r),
            if (phone.isNotEmpty)
              line(
                Icons.phone_outlined,
                // Не 9 цифр (городской, старые записи) — как пришёл.
                local.length == 9
                    ? UzbekPhoneFormatter.display('998$local')
                    : phone,
              ),
            if (address.isNotEmpty) line(Icons.location_on_outlined, address),
            if (createdBy != null)
              line(
                Icons.person_outline_rounded,
                "Yaratgan: ${farmerCreatorLabel(createdBy.fullName, createdBy.username)}",
              ),
          ],
        ),
      ),
    );
  }
}

/// Аватар + имя + INN + подзаголовок + шеврон.
class _FarmerTitleRow extends StatelessWidget {
  final int? id;
  final String? name;
  final int? inn;
  final String? subtitle;

  const _FarmerTitleRow({
    required this.id,
    required this.name,
    required this.inn,
    this.subtitle,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        FarmerAvatar(
          name: name,
          size: 40,
          heroTag: id != null ? farmerAvatarHeroTag(id!) : null,
        ),
        SizedBox(width: 12.r),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                name ?? "Nomaʼlum fermer",
                style: AppTypography.headlineSmall(context)
                    .copyWith(color: c.textPrimary),
              ),
              SizedBox(height: 2.r),
              FarmerInnLine(inn: inn?.toString() ?? "—"),
              if (subtitle != null) ...[
                SizedBox(height: 2.r),
                Text(
                  subtitle!,
                  style: AppTypography.caption(context)
                      .copyWith(color: c.textTertiary),
                ),
              ],
            ],
          ),
        ),
        Icon(Icons.chevron_right_rounded, size: 22.r, color: c.textTertiary),
      ],
    );
  }
}

// ─── Overview + my district ───────────────────────────────

class _OverviewCard extends StatelessWidget {
  final List<FarmerData> statistics;

  /// `count` с сервера — все фермеры по фильтру, а не только загруженные.
  final int? totalFarmers;

  /// Точные итоги с сервера; есть — площади не суммируем по списку.
  final StatisticsTotals? totals;

  /// Список загружен не весь — площади по нему со знаком «≥».
  final bool partial;

  const _OverviewCard({
    required this.statistics,
    this.totalFarmers,
    this.totals,
    this.partial = false,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final totalFarmers = this.totalFarmers ?? statistics.length;
    final t = totals;
    final totalArea = t?.totalArea ??
        statistics.fold<double>(
          0.0,
          (sum, farmer) => sum + (farmer.totalArea ?? 0),
        );
    final plantedArea = t?.plantedArea ??
        statistics.fold<double>(
          0.0,
          (sum, farmer) => sum + (farmer.plantedArea ?? 0),
        );
    final atLeast = partial && t == null ? "≥ " : "";
    final small =
        AppTypography.secondary(context).copyWith(color: c.textSecondary);

    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: farmerCardDecoration(context),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text("Fermerlar soni", style: small),
          FarmerRollingNumber(
            value: totalFarmers.toDouble(),
            format: FarmerRollingNumber.integer,
            // Крупнейший шаг шкалы — герой-число экрана.
            style: Theme.of(context)
                .textTheme
                .displayLarge!
                .copyWith(color: c.textPrimary),
          ),
          SizedBox(height: 4.r),
          // Две строки: разделитель «•» не повисает в конце переноса.
          FarmerRollingNumber(
            value: totalArea,
            format: (v) => "Umumiy maydon: $atLeast${farmerHectares(v)}",
            style: small,
          ),
          FarmerRollingNumber(
            value: plantedArea,
            format: (v) => "Ekilgan: $atLeast${farmerHectares(v)}",
            style: small,
          ),
        ],
      ),
    );
  }
}

/// Показывает разбивку только по своему району (не по всему региону) —
/// сад/виноградник/площади. `stat == null` значит район ещё не найден в
/// ответе региона (например у юзера district_id вне списка) — секция не
/// рендерится вообще (см. вызывающий код).
class _MyDistrictSection extends StatelessWidget {
  final DistrictAreaStat? stat;
  final bool isLoading;

  const _MyDistrictSection({required this.stat, required this.isLoading});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final s = stat;
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: farmerCardDecoration(context),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.near_me_rounded, size: 18.r, color: c.accent),
              SizedBox(width: 8.r),
              Expanded(
                child: Text(
                  s?.districtName ?? "Mening tumanim",
                  style: AppTypography.headlineSmall(context)
                      .copyWith(color: c.accent),
                ),
              ),
            ],
          ),
          SizedBox(height: 12.r),
          AnimatedSize(
            duration: AppMotion.of(context, AppMotion.page),
            curve: AppMotion.easeOut,
            alignment: Alignment.topCenter,
            child: isLoading && s == null
                ? Center(
                    child: CircularProgressIndicator(color: c.accent),
                  )
                : s == null
                    ? const SizedBox(width: double.infinity)
                    : _MetricsGrid(columns: 2, metrics: [
                        _Metric("Fermerlar", s.total.farmerCount.toDouble(),
                            FarmerRollingNumber.integer),
                        _Metric("Umumiy maydon", s.total.totalArea,
                            FarmerRollingNumber.hectares),
                        _Metric("Ekilgan", s.total.plantedArea,
                            FarmerRollingNumber.hectares),
                        _Metric(
                            "Mevazorli fermerlar",
                            s.fruitGarden.farmerCount.toDouble(),
                            FarmerRollingNumber.integer),
                        _Metric(
                            "Uzumzorli fermerlar",
                            s.vineyard.farmerCount.toDouble(),
                            FarmerRollingNumber.integer),
                      ]),
          ),
        ],
      ),
    );
  }
}

class _Metric {
  final String label;
  final double value;
  final String Function(double) format;

  const _Metric(this.label, this.value, this.format);
}

/// Сетка «подпись сверху, число снизу» без рамок и подложек. Текст не
/// ужимается: длинное переносится на вторую строку.
class _MetricsGrid extends StatelessWidget {
  final int columns;
  final List<_Metric> metrics;

  /// Мельче значения — для карточки фермера в списке.
  final bool compact;

  const _MetricsGrid({
    required this.columns,
    required this.metrics,
    this.compact = false,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final gap = 8.r;
    return LayoutBuilder(
      builder: (context, box) {
        final w = (box.maxWidth - gap * (columns - 1)) / columns;
        return Wrap(
          spacing: gap,
          runSpacing: 12.r,
          children: [
            for (final m in metrics)
              SizedBox(
                width: w,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      m.label,
                      style: AppTypography.caption(context)
                          .copyWith(color: c.textTertiary),
                    ),
                    SizedBox(height: 2.r),
                    FarmerRollingNumber(
                      value: m.value,
                      format: m.format,
                      maxLines: 2,
                      style: (compact
                              ? AppTypography.secondary(context)
                                  .copyWith(fontWeight: FontWeight.w600)
                              : AppTypography.headlineSmall(context))
                          .copyWith(color: c.textPrimary),
                    ),
                  ],
                ),
              ),
          ],
        );
      },
    );
  }
}

// ─── Summary grid: flat tiles ─────────────────────────────

class _SummaryItem {
  final String title;
  final double value;
  final String Function(double) format;
  final Color color;

  const _SummaryItem({
    required this.title,
    required this.value,
    required this.format,
    required this.color,
  });
}

class _SummaryGrid extends StatelessWidget {
  final List<FarmerData> statistics;

  /// Точные итоги с сервера; есть — суммы по списку не нужны.
  final StatisticsTotals? totals;

  /// Список загружен не весь — суммы со знаком «≥».
  final bool partial;

  const _SummaryGrid(
      {required this.statistics, this.totals, this.partial = false});

  @override
  Widget build(BuildContext context) {
    final t = totals;
    int sumI(int? Function(FarmerData) f, int Function(StatisticsTotals) exact) =>
        t != null
            ? exact(t)
            : statistics.fold<int>(0, (s, x) => s + (f(x) ?? 0));
    double sumD(double? Function(FarmerData) f,
            double Function(StatisticsTotals) exact) =>
        t != null
            ? exact(t)
            : statistics.fold<double>(0.0, (s, x) => s + (f(x) ?? 0.0));

    final c = context.colors;
    final atLeast = partial && t == null ? "≥ " : "";
    String integer(double v) => "$atLeast${FarmerRollingNumber.integer(v)}";
    String hectares(double v) => "$atLeast${FarmerRollingNumber.hectares(v)}";

    final items = [
      // Плитки без перехода: общие списки «Tasdiqlangan»/«Qayta
      // ko'rib chiqish» не учитывают фильтры этой страницы.
      _SummaryItem(
        title: "Jami plantatsiyalar",
        value: sumI((f) => f.totalPlantations, (t) => t.totalPlantations).toDouble(),
        format: integer,
        color: c.textPrimary,
      ),
      _SummaryItem(
        title: "Tasdiqlangan",
        value: sumI((f) => f.approvedPlantations, (t) => t.approvedPlantations).toDouble(),
        format: integer,
        color: c.statusApprovedText,
      ),
      _SummaryItem(
        title: "Rad etilgan",
        value: sumI((f) => f.rejectedPlantations, (t) => t.rejectedPlantations).toDouble(),
        format: integer,
        color: c.statusRejectedText,
      ),
      _SummaryItem(
        title: "Mevazorlar",
        value: sumI((f) => f.fruitGardenCount, (t) => t.fruitGardenCount).toDouble(),
        format: integer,
        color: c.textPrimary,
      ),
      _SummaryItem(
        title: "Uzumzorlar",
        value: sumI((f) => f.vineyardCount, (t) => t.vineyardCount).toDouble(),
        format: integer,
        color: c.textPrimary,
      ),
      _SummaryItem(
        title: "Umumiy maydon",
        value: sumD((f) => f.totalArea, (t) => t.totalArea),
        format: hectares,
        color: c.textPrimary,
      ),
      _SummaryItem(
        title: "Ekilgan maydon",
        value: sumD((f) => f.plantedArea, (t) => t.plantedArea),
        format: hectares,
        color: c.textPrimary,
      ),
      _SummaryItem(
        title: "Tasdiqlangan maydon",
        value: sumD((f) => f.approvedArea, (t) => t.approvedArea),
        format: hectares,
        color: c.textPrimary,
      ),
    ];

    // Masonry: высота плитки — по содержимому, без угаданного aspect ratio.
    return MasonryGridView.count(
      shrinkWrap: true,
      padding: EdgeInsets.zero,
      itemCount: items.length,
      physics: const NeverScrollableScrollPhysics(),
      crossAxisCount: Responsive.getGridColumns(context),
      mainAxisSpacing: 12.r,
      crossAxisSpacing: 12.r,
      itemBuilder: (context, index) => _SummaryTile(item: items[index]),
    );
  }
}

class _SummaryTile extends StatelessWidget {
  final _SummaryItem item;

  const _SummaryTile({required this.item});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: farmerCardDecoration(context),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            item.title,
            style:
                AppTypography.caption(context).copyWith(color: c.textTertiary),
          ),
          SizedBox(height: 4.r),
          FarmerRollingNumber(
            value: item.value,
            format: item.format,
            maxLines: 2,
            style: AppTypography.title(context).copyWith(color: item.color),
          ),
        ],
      ),
    );
  }
}

// ─── Farmers list ─────────────────────────────────────────

class _FarmersList extends StatelessWidget {
  final FarmersStatisticsVm vm;

  const _FarmersList({required this.vm});

  @override
  Widget build(BuildContext context) {
    final statistics = vm.statistics ?? const <FarmerData>[];
    return SliverMainAxisGroup(slivers: [
      const SliverToBoxAdapter(child: FarmerSectionHeader("Fermerlar röyxati")),
      SliverList.builder(
        itemCount: statistics.length,
        itemBuilder: (context, i) {
          final farmer = statistics[i];
          return FarmerStagger(
            key: ValueKey(farmer.id ?? -i - 1),
            index: i,
            child: Padding(
              padding: EdgeInsets.only(bottom: 12.r),
              child: _FarmerCard(farmer: farmer),
            ),
          );
        },
      ),
      if (vm.isLoadingMore)
        SliverToBoxAdapter(
          child: Padding(
            padding: EdgeInsets.symmetric(vertical: 24.r),
            child: Center(
              child: CircularProgressIndicator(color: context.colors.accent),
            ),
          ),
        )
      else if (vm.loadMoreError != null)
        SliverToBoxAdapter(
          child: FarmerLoadMoreError(
            message: vm.loadMoreError!,
            onRetry: vm.loadMore,
          ),
        ),
    ]);
  }
}

class _FarmerCard extends StatelessWidget {
  final FarmerData farmer;

  const _FarmerCard({required this.farmer});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    // 0% — тоже данные (нет одобренных); прячем только при null.
    final percent = farmer.approvePercent;
    const integer = FarmerRollingNumber.integer;
    const hectares = FarmerRollingNumber.hectares;

    return FarmerPressable(
      // Имя уже в тексте карточки.
      tapHint: "plantatsiyalarni köriş",
      onTap: () =>
          _openFarmerPlantations(context, farmer.id, farmer.inn, farmer.name),
      child: Container(
        padding: const EdgeInsets.all(AppSpacing.md),
        decoration: farmerCardDecoration(context),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _FarmerTitleRow(
              id: farmer.id,
              name: farmer.name,
              inn: farmer.inn,
              subtitle: farmer.lastAddedPlantations?.isNotEmpty == true
                  // Дата и время не разрываются переносом.
                  ? "Oxirgi qöşilgan: ${_formatDate(farmer.lastAddedPlantations!).replaceAll(' ', '\u00A0')}"
                  : "Yangilangan maʼlumot mavjud emas",
            ),
            SizedBox(height: 14.r),
            _MetricsGrid(
              columns: 2,
              compact: true,
              metrics: [
                _Metric("Plantatsiyalar",
                    (farmer.totalPlantations ?? 0).toDouble(), integer),
                _Metric("Tasdiqlangan",
                    (farmer.approvedPlantations ?? 0).toDouble(), integer),
                _Metric("Rad etilgan",
                    (farmer.rejectedPlantations ?? 0).toDouble(), integer),
                _Metric("Mevazorlar", (farmer.fruitGardenCount ?? 0).toDouble(),
                    integer),
                _Metric("Uzumzorlar", (farmer.vineyardCount ?? 0).toDouble(),
                    integer),
                _Metric("Umumiy maydon", farmer.totalArea ?? 0, hectares),
                _Metric("Ekilgan", farmer.plantedArea ?? 0, hectares),
                if (percent != null)
                  _Metric("Tasdiqlaş %", percent, (v) => "${farmerInt(v)}%"),
              ],
            ),
            if (percent != null) ...[
              SizedBox(height: 12.r),
              FarmerGrowBar(fraction: percent / 100, color: c.accent),
            ],
          ],
        ),
      ),
    );
  }

  String _formatDate(String dateString) {
    try {
      // Парсим ISO 8601 формат (например: 2025-10-18T07:24:03.910158Z)
      final date = DateTime.parse(dateString);
      return app_date.DateUtils.formatDateTime(date.toLocal());
    } catch (e) {
      // Если не удалось распарсить, возвращаем исходную строку
      return dateString;
    }
  }
}

// ─── Skeleton ─────────────────────────────────────────────

class _StatsSkeleton extends StatelessWidget {
  const _StatsSkeleton();

  @override
  Widget build(BuildContext context) {
    // minHeight, не height: высота масштабируется (.r), а отступы нет —
    // на узких экранах фиксированная высота давала overflow.
    Widget card(double height, List<Widget> children) => Container(
          constraints: BoxConstraints(minHeight: height.r),
          padding: const EdgeInsets.all(AppSpacing.md),
          decoration: farmerCardDecoration(context),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: children,
          ),
        );
    final tile = card(76, [
      const FarmerSkeletonBlock(width: 90, height: 10),
      SizedBox(height: 12.r),
      const FarmerSkeletonBlock(width: 60, height: 18),
    ]);
    return ExcludeSemantics(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          card(124, [
            const FarmerSkeletonBlock(width: 110, height: 12),
            SizedBox(height: 12.r),
            const FarmerSkeletonBlock(width: 60, height: 36),
            SizedBox(height: 12.r),
            const FarmerSkeletonBlock(width: 220, height: 12),
          ]),
          SizedBox(height: 16.r),
          Row(children: [
            Expanded(child: tile),
            SizedBox(width: 12.r),
            Expanded(child: tile),
          ]),
          SizedBox(height: 12.r),
          Row(children: [
            Expanded(child: tile),
            SizedBox(width: 12.r),
            Expanded(child: tile),
          ]),
        ],
      ),
    );
  }
}

/// Сводка считается по загруженным страницам («≥») — честно говорим об
/// этом, пока не догружен весь список. Левый край — как у текста карточек.
class _PartialNote extends StatelessWidget {
  final int loaded;
  final int total;

  const _PartialNote({required this.loaded, required this.total});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
      child: Text(
        "Yiğindilar yuklangan ${farmerInt(loaded)}\u00A0ta fermer böyiça "
        "(jami ${farmerInt(total)}\u00A0ta)",
        style: AppTypography.caption(context)
            .copyWith(color: context.colors.textSecondary),
      ),
    );
  }
}
