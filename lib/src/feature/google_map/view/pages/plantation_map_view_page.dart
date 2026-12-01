import 'package:agro_employee_public/src/core/utils/area_format.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:agro_employee_public/design_system/components/glass.dart';
import 'package:agro_employee_public/design_system/tokens/adaptive_colors.dart';
import 'package:agro_employee_public/design_system/tokens/radii.dart';
import 'package:agro_employee_public/design_system/tokens/typography.dart';
import 'package:agro_employee_public/localization/app_strings.dart';

import '../../../../core/widgets/custom_app_bar_widget.dart';
import '../../../../core/widgets/error_state_widget.dart';
import '../../map_colors.dart';
import '../../vm/plantation_map_view_vm.dart';

final plantationMapViewVM = ChangeNotifierProvider.autoDispose
    .family<PlantationMapViewVm, int>((ref, id) {
  return PlantationMapViewVm(id);
});

class PlantationMapViewPage extends ConsumerStatefulWidget {
  final int plantationId;

  /// Сырой JSON детали: контур рисуется сразу, даже если related-map не ответил.
  final Map<String, dynamic>? detailJson;
  const PlantationMapViewPage(
      {super.key, required this.plantationId, this.detailJson});

  @override
  ConsumerState<PlantationMapViewPage> createState() =>
      _PlantationMapViewPageState();
}

class _PlantationMapViewPageState extends ConsumerState<PlantationMapViewPage> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final vm = ref.read(plantationMapViewVM(widget.plantationId));
      final detail = widget.detailJson;
      if (detail != null) vm.initializeFromDetailData(detail);
      vm.loadRelatedPlantations();
    });
  }

  @override
  Widget build(BuildContext context) {
    final vm = ref.watch(plantationMapViewVM(widget.plantationId));
    final current = vm.currentPlantation;
    // На низком zoom прячем соседей — десятки наложенных контуров
    // нечитаемы и тяжелы. Свой контур, ради которого открыта карта, — всегда.
    final id = widget.plantationId;
    bool shown(String objectId, String prefix) =>
        vm.arePolygonsVisible || objectId == '$prefix$id';

    return Scaffold(
      backgroundColor: context.colors.background,
      appBar: const CustomAppBarWidget(
        title: "Xarita",
        canPop: true,
      ),
      body: vm.isLoading && current == null
          ? Center(
              child: CircularProgressIndicator(color: context.colors.accent))
          : vm.errorMessage != null
              ? ErrorStateWidget(
                  errorMessage: vm.errorMessage!,
                  onTap: vm.loadRelatedPlantations,
                )
              : Stack(
                  children: [
                    GoogleMap(
                      initialCameraPosition: CameraPosition(
                        target: vm.initialPosition,
                        zoom: 14,
                      ),
                      onMapCreated: vm.onMapCreated,
                      onCameraMove: vm.onCameraMove,
                      mapType: MapType.satellite,
                      zoomControlsEnabled: false,
                      polygons: {
                        ...vm.regionBoundaries, // Границы области (внизу)
                        ...vm.polygons
                            .where((p) => shown(p.polygonId.value, 'polygon_')),
                      },
                      polylines: vm.polylines
                          .where((p) => shown(p.polylineId.value, 'polyline_'))
                          .toSet(),
                      circles: vm.circles
                          .where((c) => shown(c.circleId.value, 'circle_'))
                          .toSet(),
                    ),

                    // Площадь, периметр и легенда — сверху: нижний левый
                    // угол занимает логотип Google, его перекрывать нельзя.
                    Positioned(
                      top: 16,
                      left: 16,
                      right: 16,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (current != null &&
                              current.coordinates.isNotEmpty) ...[
                            if (current.totalArea != null) ...[
                              _infoChip(
                                'Maydon: ',
                                formatHectares(current.totalArea!),
                              ),
                              const SizedBox(height: 8),
                            ],
                            _infoChip(
                              'Perimetr: ',
                              formatMeters(
                                  vm.calculatePerimeter(current.coordinates)),
                            ),
                            const SizedBox(height: 8),
                          ],
                          GlassSurface.surface(
                            compact: true,
                            // Легенда может переноситься — не капсула.
                            borderRadius: BorderRadius.circular(AppRadii.lg),
                            padding: const EdgeInsets.symmetric(
                                horizontal: 16, vertical: 12),
                            child: const Wrap(
                              spacing: 14,
                              runSpacing: 6,
                              children: [
                                MapLegendItem(
                                  color: MapColors.approved,
                                  label: AppStrings.approved,
                                ),
                                MapLegendItem(
                                  color: MapColors.pending,
                                  label: AppStrings.pending,
                                ),
                                MapLegendItem(
                                  color: MapColors.rejected,
                                  label: AppStrings.rejected,
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
    );
  }

  /// Плашка «подпись значение» над картой: подпись приглушённая,
  /// значение полужирное с табличными цифрами.
  Widget _infoChip(String label, String value) {
    final c = context.colors;
    return GlassSurface.surface(
      compact: true,
      borderRadius: BorderRadius.circular(AppRadii.lg),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      child: Text.rich(
        TextSpan(children: [
          TextSpan(text: label, style: TextStyle(color: c.textSecondary)),
          TextSpan(
            text: value,
            style: TextStyle(
              color: c.textPrimary,
              fontWeight: FontWeight.w600,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ]),
        style: AppTypography.bodyLarge(context),
      ),
    );
  }
}
