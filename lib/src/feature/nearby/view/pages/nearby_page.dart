import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

import 'package:agro_employee_public/design_system/components/controls.dart';
import 'package:agro_employee_public/design_system/tokens/adaptive_colors.dart';
import 'package:agro_employee_public/design_system/tokens/motion.dart';
import 'package:agro_employee_public/design_system/tokens/radii.dart';
import 'package:agro_employee_public/design_system/tokens/spacing.dart';
import 'package:agro_employee_public/design_system/tokens/typography.dart';
import 'package:agro_employee_public/design_system/utils/responsive.dart';

import '../../../../../localization/app_strings.dart';
import '../../../../core/routes/app_route_names.dart';
import '../../../../core/setting/setup.dart' show districtId;
import '../../../../core/widgets/custom_app_bar_widget.dart';
import '../../../../core/widgets/empty_state_widget.dart';
import '../../../../core/widgets/load_error_banner.dart';
import '../../../../core/widgets/search_bar_widget.dart';
import '../../../../data/model/plantation/nearby_plantation_model.dart';
import '../../../../data/repository/app_repository_impl.dart';
import '../../../google_map/view/pages/create_map_page.dart';
import '../../../google_map/vm/create_map_page_vm.dart';
import '../../../home/view/widgets/home_ui.dart';
import '../../../tasks/view/widgets/section_ui.dart';
import '../../vm/nearby_vm.dart';
import '../widgets/contour_drawing_layer.dart';
import '../widgets/nearby_filter_sheet.dart';
import '../widgets/nearby_plantation_card.dart';
import '../../../../core/utils/check_before_open.dart';
import 'package:agro_employee_public/src/core/widgets/gps_required_banner.dart';

final nearbyVM = ChangeNotifierProvider.autoDispose<NearbyVm>((ref) {
  return NearbyVm(AppRepositoryImpl());
});

class NearbyPage extends ConsumerStatefulWidget {
  const NearbyPage({super.key});

  @override
  ConsumerState<NearbyPage> createState() => _NearbyPageState();
}

class _NearbyPageState extends ConsumerState<NearbyPage> {
  /// «+» — рисование новой плантации на этой же карте, без перехода.
  bool _drawing = false;
  final _drawKey = GlobalKey<ContourDrawingLayerState>();

  void _startDrawing(NearbyVm vm) {
    if (vm.mapController == null) return;
    setState(() {
      vm.clearSelection();
      _drawing = true;
    });
  }

  void _stopDrawing() {
    setState(() => _drawing = false);
    // Пока рисовали, соседи «рядом» не грузились — догружаем, где стоим.
    ref.read(nearbyVM).onCameraIdle();
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(nearbyVM).init();
    });
  }

  Future<void> _openFilters(NearbyVm vm) async {
    await vm.loadDictionaries();
    if (!mounted) return;
    final result = await showNearbyFilterSheet(
      context,
      initial: vm.filter,
      districts: vm.districts,
      fruits: vm.fruits,
      myDistrictAvailable: districtId > 0,
    );
    if (result != null) vm.applyFilter(result);
  }

  @override
  Widget build(BuildContext context) {
    final vm = ref.watch(nearbyVM);
    // Рисование — на этой же карте: меняются шапка и слои, карта остаётся.
    final drawVm = _drawing ? ref.watch(mapPageVM) : null;
    final c = context.colors;

    return PopScope(
      canPop: !_drawing,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _drawKey.currentState?.back();
      },
      child: Scaffold(
        backgroundColor: c.background,
        appBar: _drawing
            ? CustomAppBarWidget(
                title: AppStrings.nearbyNewArea,
                canPop: true,
                // maybePop — чтобы сработал PopScope с подтверждением.
                onBackPressed: () => Navigator.of(context).maybePop(),
                actions: [
                  Padding(
                    padding: const EdgeInsets.only(right: 12),
                    child: FilledButton.icon(
                      onPressed: () => _drawKey.currentState?.next(),
                      icon: const Icon(Icons.arrow_forward_rounded, size: 20),
                      label: const Text("Keyingi"),
                      style: FilledButton.styleFrom(
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppSpacing.md,
                          vertical: AppSpacing.sm,
                        ),
                      ),
                    ),
                  ),
                ],
              )
            : CustomAppBarWidget(
                title: AppStrings.nearbyTitle,
                canPop: true,
                actions: [
                  IconButton(
                    tooltip: AppStrings.nearbyFilters,
                    color: c.accent,
                    onPressed: () => _openFilters(vm),
                    icon: Badge(
                      isLabelVisible: vm.filter.hasFilters,
                      smallSize: 8,
                      backgroundColor: c.accent,
                      child: const Icon(Icons.tune_rounded),
                    ),
                  ),
                ],
              ),
        // «+» — рисование на карте, поэтому только в режиме карты (в списке
        // он закрывал «Xaritada»). Прячется под карточкой выбранной плантации.
        floatingActionButton: _drawing || !vm.showMap || vm.selected != null
            ? null
            : FloatingActionButton(
                heroTag: 'nearbyFab',
                tooltip: AppStrings.buttonAdd,
                onPressed: () => _startDrawing(vm),
                child: const Icon(Icons.add_rounded, size: 28),
              ),
        body: GpsRequiredBanner(
            child: Column(
          children: [
            // Скрыты, но на месте: иначе карта ниже пересоздалась бы.
            Visibility(
              visible: !_drawing,
              maintainState: true,
              child: SearchBarWidget(
                placeholder: AppStrings.nearbySearchHint,
                onSearchChanged: vm.setSearch,
              ),
            ),
            Visibility(visible: !_drawing, child: _TopBar(vm: vm)),
            Expanded(
              // IndexedStack держит карту живой: при возврате со списка
              // камера и загруженные контуры остаются на месте.
              child: IndexedStack(
                index: _drawing || vm.showMap ? 0 : 1,
                children: [
                  _MapView(
                    vm: vm,
                    drawVm: drawVm,
                    drawing: drawVm == null
                        ? null
                        : ContourDrawingLayer(
                            key: _drawKey,
                            controller: vm.mapController!,
                            camera: vm.lastCamera,
                            neighbours: vm.mapPlantations,
                            onClose: _stopDrawing,
                          ),
                  ),
                  _ListView(vm: vm),
                ],
              ),
            ),
          ],
        )),
      ),
    );
  }
}

class _TopBar extends StatelessWidget {
  final NearbyVm vm;

  const _TopBar({required this.vm});

  @override
  Widget build(BuildContext context) {
    final pills = _activeFilterPills(vm);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding:
              const EdgeInsets.symmetric(horizontal: AppSpacing.screenPadding),
          child: AppSegmentedControl<bool>(
            segments: const {
              true: AppStrings.nearbyMap,
              false: AppStrings.nearbyList,
            },
            selected: vm.showMap,
            onChanged: vm.setShowMap,
          ),
        ),
        if (pills.isNotEmpty)
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.screenPadding),
            child: Row(
              children: [
                for (final pill in pills) ...[
                  pill,
                  const SizedBox(width: AppSpacing.sm)
                ],
              ],
            ),
          ),
      ],
    );
  }

  /// По «пилюле» на вид фильтра; нажатие снимает весь вид.
  List<Widget> _activeFilterPills(NearbyVm vm) {
    final f = vm.filter;
    final pills = <Widget>[];
    Widget pill(String label, NearbyFilter next) => FilterPill(
          label: label,
          icon: Icons.close_rounded,
          selected: true,
          onTap: () => vm.applyFilter(next),
        );

    for (final status in f.statuses) {
      pills.add(pill(nearbyStatusLabel(status),
          f.copyWith(statuses: {...f.statuses}..remove(status))));
    }

    if (f.districtIds.isNotEmpty || f.regionId != null) {
      final names = f.districtIds.isNotEmpty
          ? vm.districts
              .where((d) => f.districtIds.contains(d.id))
              .map((d) => d.name)
          : vm.districts
              .where((d) => d.regionId == f.regionId)
              .map((d) => d.regionName)
              .take(1);
      pills.add(pill(
        names.isEmpty ? AppStrings.nearbyDistrict : names.join(", "),
        f.copyWith(regionId: () => null, districtIds: const {}),
      ));
    }

    if (f.fruitIds.isNotEmpty) {
      final names =
          vm.fruits.where((x) => f.fruitIds.contains(x.id)).map((x) => x.name);
      pills.add(pill(
        names.isEmpty ? AppStrings.nearbyFruit : names.join(", "),
        f.copyWith(fruitIds: const {}),
      ));
    }

    if (f.myDistrict) {
      final name = vm.districts
          .where((d) => d.id == districtId)
          .map((d) => d.name)
          .firstOrNull;
      pills.add(pill(name ?? AppStrings.nearbyOnlyMyDistrict,
          f.copyWith(myDistrict: false)));
    }

    if (f.mine) {
      pills.add(pill(AppStrings.nearbyOnlyMine, f.copyWith(mine: false)));
    }
    return pills;
  }
}

class _MapView extends StatelessWidget {
  final NearbyVm vm;

  /// Рисование контура: его слои вместо плантаций «рядом», [drawing] —
  /// прицел и кнопки поверх той же карты.
  final CreateMapPageVm? drawVm;
  final Widget? drawing;

  const _MapView({required this.vm, this.drawVm, this.drawing});

  static const _clusterId = ClusterManagerId('nearby_cluster');

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final polygons = <Polygon>{};
    final markers = <Marker>{};

    for (final p in vm.mapPlantations) {
      final color = nearbyMapColor(p.status);
      final isSelected = vm.selected?.id == p.id;
      if (vm.showPolygons && p.coordinates.length >= 3) {
        polygons.add(Polygon(
          polygonId: PolygonId('nearby_${p.id}'),
          points: [for (final (lat, lng) in p.coordinates) LatLng(lat, lng)],
          fillColor: color.withValues(alpha: isSelected ? 0.4 : 0.2),
          strokeColor: color,
          // Свои — толще, выбранная — ещё толще.
          strokeWidth: isSelected ? 5 : (p.isMine ? 4 : 2),
          consumeTapEvents: true,
          onTap: () => vm.select(p),
        ));
      } else if (p.hasCenter) {
        markers.add(Marker(
          markerId: MarkerId('nearby_${p.id}'),
          position: LatLng(p.centerLat!, p.centerLng!),
          icon: BitmapDescriptor.defaultMarkerWithHue(_hueFor(p.status)),
          clusterManagerId: _clusterId,
          onTap: () => vm.select(p),
        ));
      }
    }

    final banner = _bannerText(vm);
    final selected = vm.selected;
    final draw = drawVm;
    final nearbyCluster = ClusterManager(
      clusterManagerId: _clusterId,
      onClusterTap: (cluster) => vm.mapController?.animateCamera(
        CameraUpdate.newLatLngZoom(cluster.position, NearbyVm.polygonZoom),
      ),
    );

    return Stack(
      children: [
        GoogleMap(
          // Карта одна на страницу (и для рисования); lastCamera — на случай
          // пересоздания страницы.
          initialCameraPosition: vm.lastCamera ??
              const CameraPosition(
                target: NearbyVm.fallbackCenter,
                zoom: NearbyVm.fallbackZoom,
              ),
          // Как на остальных картах приложения: участки видны на снимке.
          mapType: MapType.satellite,
          onMapCreated: vm.onMapCreated,
          onCameraMove: (position) {
            vm.onCameraMove(position);
            draw?.onClusterCameraMove(position);
          },
          // Пока рисуют, грузятся соседи для проверки, а не плантации «рядом».
          onCameraIdle: draw?.onCameraIdle ?? vm.onCameraIdle,
          onTap: draw?.onTap ?? (_) => vm.clearSelection(),
          // Слой включаем после выдачи разрешения: плагин не перечитывает
          // разрешение, пока флаг не изменится. При рисовании — своя стрелка.
          myLocationEnabled: draw == null && vm.myLocation != null,
          myLocationButtonEnabled: draw == null,
          zoomControlsEnabled: false,
          mapToolbarEnabled: false,
          polylines: draw?.polylines ?? const {},
          polygons: draw == null
              ? {...vm.regionBoundaries, ...polygons}
              : {
                  ...vm.regionBoundaries,
                  if (draw.arePolygonsVisible) ...draw.nearbyPolygons,
                  ...draw.polygons,
                },
          markers: draw?.markers ?? markers,
          // Маркеры соседей при рисовании ссылаются на менеджер VM рисования.
          clusterManagers: {nearbyCluster, ...?draw?.clusterManagers},
        ),
        if (drawing != null) drawing!,
        if (draw == null && vm.isMapLoading)
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: LinearProgressIndicator(
              minHeight: 2,
              color: c.accent,
              backgroundColor: Colors.transparent,
            ),
          ),
        if (draw == null && banner != null)
          Positioned(
            top: AppSpacing.ms,
            left: AppSpacing.screenPadding,
            right: 64, // не перекрывать нативную кнопку «моё местоположение»
            child: _MapBanner(text: banner),
          ),
        if (draw == null)
          Positioned(
            left: AppSpacing.screenPadding,
            right: AppSpacing.screenPadding,
            bottom: AppSpacing.ms,
            child: SafeArea(
              top: false,
              child: AnimatedSwitcher(
                duration: AppMotion.of(context, AppMotion.normal),
                child: selected == null
                    ? const SizedBox.shrink()
                    : Material(
                        key: ValueKey(selected.id),
                        color: c.surfaceVariant,
                        elevation: 4,
                        clipBehavior: Clip.antiAlias,
                        borderRadius: BorderRadius.circular(AppRadii.card),
                        child: NearbyPlantationCard(
                          plantation: selected,
                          actions: [
                            if (vm.canOpenSelected)
                              TextButton(
                                onPressed: () => pushPlantation<void>(
                                  context,
                                  AppRouteNames.plantationView,
                                  selected.id,
                                ),
                                child: const Text(AppStrings.nearbyDetails),
                              ),
                            IconButton(
                              tooltip: MaterialLocalizations.of(context)
                                  .closeButtonTooltip,
                              onPressed: vm.clearSelection,
                              icon: Icon(Icons.close_rounded,
                                  color: c.textSecondary),
                            ),
                          ],
                        ),
                      ),
              ),
            ),
          ),
      ],
    );
  }

  String? _bannerText(NearbyVm vm) {
    if (vm.mapNeedsZoom) {
      return vm.locationUnavailable
          ? AppStrings.nearbyLocationOff
          : AppStrings.nearbyZoomIn;
    }
    if (vm.mapError != null) return vm.mapError;
    if (vm.mapTooMany) return AppStrings.nearbyTooMany;
    return null;
  }

  double _hueFor(String status) => switch (nearbyStatus(status).$2) {
        AppStatus.approved => BitmapDescriptor.hueGreen,
        AppStatus.rejected => BitmapDescriptor.hueRed,
        _ => BitmapDescriptor.hueOrange,
      };
}

class _MapBanner extends StatelessWidget {
  final String text;

  const _MapBanner({required this.text});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Material(
      color: c.surfaceVariant,
      elevation: 2,
      borderRadius: BorderRadius.circular(AppRadii.input),
      child: Padding(
        padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.ms, vertical: AppSpacing.sm + 2),
        child: Row(
          children: [
            Icon(Icons.info_outline_rounded, size: 18, color: c.textSecondary),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: Text(
                text,
                style: AppTypography.secondary(context)
                    .copyWith(color: c.textPrimary),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ListView extends StatelessWidget {
  final NearbyVm vm;

  const _ListView({required this.vm});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final String state;
    final Widget child;
    if (vm.isLoading && vm.items.isEmpty) {
      state = 'loading';
      child = const PlantationSkeletonList();
    } else {
      state = vm.items.isEmpty ? 'empty' : 'list';
      child = RefreshIndicator(
        onRefresh: vm.refreshList,
        color: c.accent,
        backgroundColor: c.surfaceVariant,
        child: vm.items.isEmpty
            ? FullHeightScroll(
                // После ошибки «пока нет» — неправда: причина в тосте.
                child: vm.errorMessage != null
                    ? const EmptyStateWidget(message: AppStrings.pullToRefresh)
                    : const EmptyStateWidget(
                        message: AppStrings.nearbyEmpty,
                        subMessage: AppStrings.pullToRefresh,
                      ),
              )
            : _buildList(context),
      );
    }
    // Ошибка — тостом: список или пустое состояние остаются, повтор —
    // pull-to-refresh. На карте ошибка — своей плашкой (mapError).
    return LoadErrorBanner(
      source: vm,
      error: vm.errorMessage,
      // Список под картой в IndexedStack: там ошибка — плашкой mapError.
      // Ошибку списка покажем, когда переключатся на список.
      active: !vm.showMap,
      child: StateSwitcher(state: state, child: child),
    );
  }

  Widget _buildList(BuildContext context) {
    final last = vm.items.length - 1;
    const r = Radius.circular(AppRadii.card);
    return Center(
      child: ConstrainedBox(
        constraints:
            BoxConstraints(maxWidth: Responsive.getMaxContentWidth(context)),
        child: NotificationListener<ScrollNotification>(
          // Бесконечная прокрутка: следующая страница заранее, до конца.
          onNotification: (n) {
            if (n.metrics.extentAfter < 600) vm.loadList(isLoadMore: true);
            return false;
          },
          child: CustomScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            slivers: [
              if (!vm.listSortedByDistance)
                const SliverPadding(
                  padding: EdgeInsets.fromLTRB(AppSpacing.screenPadding, 4,
                      AppSpacing.screenPadding, AppSpacing.sm),
                  sliver: SliverToBoxAdapter(
                    child: _MapBanner(text: AppStrings.nearbyListNoLocation),
                  ),
                ),
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(
                    AppSpacing.screenPadding, 4, AppSpacing.screenPadding, 0),
                sliver: DecoratedSliver(
                  decoration: BoxDecoration(
                    color: context.colors.surfaceVariant,
                    borderRadius: const BorderRadius.all(r),
                  ),
                  sliver: SliverList.separated(
                    itemCount: vm.items.length,
                    separatorBuilder: (_, __) =>
                        const GroupedDivider(indent: AppSpacing.cardPadding),
                    itemBuilder: (context, index) {
                      final p = vm.items[index];
                      return ClipRRect(
                        key: ValueKey(p.id),
                        borderRadius: BorderRadius.vertical(
                          top: index == 0 ? r : Radius.zero,
                          bottom: index == last ? r : Radius.zero,
                        ),
                        child: NearbyPlantationCard(
                          plantation: p,
                          onTap: p.hasCenter ? () => vm.showOnMap(p) : null,
                          actions: [
                            if (p.hasCenter)
                              TextButton(
                                onPressed: () => vm.showOnMap(p),
                                child: const Text(AppStrings.nearbyOnMap),
                              ),
                          ],
                        ),
                      );
                    },
                  ),
                ),
              ),
              SliverToBoxAdapter(
                child: SizedBox(
                  height: 64,
                  child: vm.isFetchingMore
                      ? const Center(child: CircularProgressIndicator())
                      : null,
                ),
              ),
              SliverPadding(
                padding: EdgeInsets.only(
                    bottom: MediaQuery.paddingOf(context).bottom),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
