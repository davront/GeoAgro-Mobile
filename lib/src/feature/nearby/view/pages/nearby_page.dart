import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';
import 'package:go_router/go_router.dart';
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
import '../../../../core/widgets/error_state_widget.dart';
import '../../../../core/widgets/search_bar_widget.dart';
import '../../../../data/model/plantation/nearby_plantation_model.dart';
import '../../../../data/repository/app_repository_impl.dart';
import '../../../google_map/view/pages/create_map_page.dart';
import '../../../home/view/widgets/home_ui.dart';
import '../../../tasks/view/widgets/section_ui.dart';
import '../../vm/nearby_vm.dart';
import '../widgets/nearby_filter_sheet.dart';
import '../widgets/nearby_plantation_card.dart';

final nearbyVM = ChangeNotifierProvider.autoDispose<NearbyVm>((ref) {
  return NearbyVm(AppRepositoryImpl());
});

class NearbyPage extends ConsumerStatefulWidget {
  const NearbyPage({super.key});

  @override
  ConsumerState<NearbyPage> createState() => _NearbyPageState();
}

class _NearbyPageState extends ConsumerState<NearbyPage> {
  /// «+» — рисование новой плантации на этой же странице, без перехода.
  bool _drawing = false;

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
    final c = context.colors;

    // Режим рисования — прежний экран «Xarita» целиком: свои шапка,
    // проверки GPS и наложения, «Keyingi» → фермер → форма.
    if (_drawing) {
      return CreateMapPage(onClose: () => setState(() => _drawing = false));
    }

    return Scaffold(
      backgroundColor: c.background,
      appBar: CustomAppBarWidget(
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
      // «+» как на главной: увидел свободный участок — сразу добавляет.
      // Прячется под карточкой выбранной плантации, иначе перекрывает её.
      floatingActionButton: vm.showMap && vm.selected != null
          ? null
          : FloatingActionButton(
              heroTag: 'nearbyFab',
              tooltip: AppStrings.buttonAdd,
              onPressed: () => setState(() {
                vm.clearSelection();
                _drawing = true;
              }),
              child: const Icon(Icons.add_rounded, size: 28),
            ),
      body: Column(
        children: [
          SearchBarWidget(
            placeholder: AppStrings.nearbySearchHint,
            onSearchChanged: vm.setSearch,
          ),
          _TopBar(vm: vm),
          Expanded(
            // IndexedStack держит карту живой: при возврате со списка
            // камера и загруженные контуры остаются на месте.
            child: IndexedStack(
              index: vm.showMap ? 0 : 1,
              children: [
                _MapView(vm: vm),
                _ListView(vm: vm),
              ],
            ),
          ),
        ],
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

  const _MapView({required this.vm});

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

    return Stack(
      children: [
        GoogleMap(
          // После рисования карта пересоздаётся — открываем там же.
          initialCameraPosition: vm.lastCamera ??
              const CameraPosition(
                target: NearbyVm.fallbackCenter,
                zoom: NearbyVm.fallbackZoom,
              ),
          // Как на остальных картах приложения: участки видны на снимке.
          mapType: MapType.satellite,
          onMapCreated: vm.onMapCreated,
          onCameraMove: vm.onCameraMove,
          onCameraIdle: vm.onCameraIdle,
          onTap: (_) => vm.clearSelection(),
          // Слой включаем после выдачи разрешения: плагин не перечитывает
          // разрешение, пока флаг не изменится.
          myLocationEnabled: vm.myLocation != null,
          myLocationButtonEnabled: true,
          zoomControlsEnabled: false,
          mapToolbarEnabled: false,
          polygons: {...vm.regionBoundaries, ...polygons},
          markers: markers,
          clusterManagers: {
            ClusterManager(
              clusterManagerId: _clusterId,
              onClusterTap: (cluster) => vm.mapController?.animateCamera(
                CameraUpdate.newLatLngZoom(
                    cluster.position, NearbyVm.polygonZoom),
              ),
            ),
          },
        ),
        if (vm.isMapLoading)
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
        if (banner != null)
          Positioned(
            top: AppSpacing.ms,
            left: AppSpacing.screenPadding,
            right: 64, // не перекрывать нативную кнопку «моё местоположение»
            child: _MapBanner(text: banner),
          ),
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
                              onPressed: () => context.push(
                                "${AppRouteNames.home}${AppRouteNames.plantationView}",
                                extra: selected.id,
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

  double _hueFor(String status) => switch (status) {
        NearbyStatus.approved => BitmapDescriptor.hueGreen,
        NearbyStatus.rejected => BitmapDescriptor.hueRed,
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
    } else if (vm.errorMessage != null && vm.items.isEmpty) {
      state = 'error';
      child = ErrorStateWidget(
        errorMessage: vm.errorMessage!,
        onTap: vm.loadList,
      );
    } else {
      state = vm.items.isEmpty ? 'empty' : 'list';
      child = RefreshIndicator(
        onRefresh: vm.refreshList,
        color: c.accent,
        backgroundColor: c.surfaceVariant,
        child: vm.items.isEmpty
            ? const FullHeightScroll(
                child: EmptyStateWidget(
                  message: AppStrings.nearbyEmpty,
                  subMessage: AppStrings.pullToRefresh,
                ),
              )
            : _buildList(context),
      );
    }
    return StateSwitcher(state: state, child: child);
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
                  height: 96, // последняя строка не уходит под «+»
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
